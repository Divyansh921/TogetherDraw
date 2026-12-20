"""Trains the bundled on-device Quick, Draw! drawing classifier.

The labels come from ``assets/words.json`` so every word the game can offer has
a classifier class. Bitmaps are downloaded from the official Quick, Draw!
``numpy_bitmap`` files (Google Creative Lab, CC BY 4.0), cached locally, and a
small MLP is trained with NumPy only. The exported binary format is read by
``lib/src/round/quickdraw_classifier.dart``:

    "QDM1" | uint32-LE header length | UTF-8 JSON header | little-endian f32
    weights: w1 (784 x h1), b1 (h1), w2 (h1 x h2), b2 (h2), w3 (h2 x K), b3 (K)

Usage (from ``togetherdraw_server``):
    python tool/train_quickdraw_model.py [--epochs 12] [--cache-dir DIR]
"""

import argparse
import concurrent.futures
import json
import os
import pathlib
import struct
import tempfile
import time
import urllib.parse
import urllib.request

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[1]
WORDS_PATH = ROOT / 'assets' / 'words.json'
MODEL_OUT = ROOT / 'assets' / 'quickdraw_model.bin'
BASE_URL = 'https://storage.googleapis.com/quickdraw_dataset/full/numpy_bitmap/'

PER_CLASS = 1000
TRAIN_PER_CLASS = 850
HIDDEN1 = 512
HIDDEN2 = 256
BATCH = 128
LR = 0.001
WEIGHT_DECAY = 1e-5
SEED = 42


def fetch_class(label, cache_dir=None):
    url = BASE_URL + urllib.parse.quote(label) + '.npy'
    last_err = None
    for attempt in range(5):
        try:
            meta_req = urllib.request.Request(url, headers={'Range': 'bytes=0-255'})
            with urllib.request.urlopen(meta_req, timeout=60) as response:
                head = response.read()
            header_len = int.from_bytes(head[8:10], 'little')
            data_start = 10 + header_len
            end = data_start + PER_CLASS * 784 - 1
            req = urllib.request.Request(url, headers={'Range': f'bytes=0-{end}'})
            with urllib.request.urlopen(req, timeout=120) as response:
                raw = response.read()
            body = raw[data_start:data_start + PER_CLASS * 784]
            if len(body) != PER_CLASS * 784:
                raise ValueError(
                    f'expected {PER_CLASS * 784} data bytes, got {len(body)} '
                    f'(header_len={header_len})'
                )
            arr = np.frombuffer(body, dtype=np.uint8).reshape(PER_CLASS, 784).copy()
            return label, arr
        except Exception as error:  # noqa: BLE001 - retry network/range errors
            last_err = error
            time.sleep(1 + attempt * 2)
    raise RuntimeError(f'failed to download {label!r}: {last_err}')


def load_dataset(labels, cache_dir):
    os.makedirs(cache_dir, exist_ok=True)
    data_cache = os.path.join(cache_dir, 'quickdraw_shuffled.npy')
    labels_cache = os.path.join(cache_dir, 'quickdraw_labels.json')
    if os.path.exists(data_cache) and os.path.exists(labels_cache):
        cached_labels = json.load(open(labels_cache, encoding='utf-8'))
        if cached_labels != labels:
            raise SystemExit('cache labels mismatch; use an empty --cache-dir')
        print('loading cached shuffled dataset', flush=True)
        return np.load(data_cache, mmap_mode='r')

    arrays = [None] * len(labels)
    with concurrent.futures.ThreadPoolExecutor(max_workers=24) as executor:
        futures = {
            executor.submit(fetch_class, label): i for i, label in enumerate(labels)
        }
        done = 0
        for future in concurrent.futures.as_completed(futures):
            index = futures[future]
            _, arr = future.result()
            arrays[index] = arr
            done += 1
            if done % 25 == 0 or done == len(labels):
                print(f'downloaded {done}/{len(labels)}', flush=True)

    data = np.stack(arrays, axis=0)  # (K, PER_CLASS, 784) uint8
    rng_split = np.random.default_rng(SEED)
    for class_index in range(len(labels)):
        data[class_index] = data[class_index][rng_split.permutation(PER_CLASS)]
    np.save(data_cache, data)
    json.dump(labels, open(labels_cache, 'w', encoding='utf-8'))
    print('saved shuffled dataset cache', data.shape, flush=True)
    return np.load(data_cache, mmap_mode='r')


def train(epochs, cache_dir):
    words = json.load(open(WORDS_PATH, encoding='utf-8'))
    labels = [entry['word'] for entry in words]
    if len(labels) != len(set(labels)):
        raise SystemExit('assets/words.json contains duplicate words')
    print(f'{len(labels)} classes', flush=True)

    cache = load_dataset(labels, cache_dir)
    k = len(labels)
    x_train = np.ascontiguousarray(
        np.asarray(cache[:, :TRAIN_PER_CLASS, :])
    ).reshape(-1, 784)
    x_val = np.ascontiguousarray(
        np.asarray(cache[:, TRAIN_PER_CLASS:, :])
    ).reshape(-1, 784)
    y_train = np.repeat(np.arange(k, dtype=np.int64), TRAIN_PER_CLASS)
    y_val = np.repeat(np.arange(k, dtype=np.int64), PER_CLASS - TRAIN_PER_CLASS)
    print('train', x_train.shape, 'val', x_val.shape, flush=True)

    rng = np.random.default_rng(SEED)

    def init_w(fan_in, fan_out):
        return (rng.standard_normal((fan_in, fan_out)) * np.sqrt(2.0 / fan_in)).astype(
            np.float32
        )

    w1 = init_w(784, HIDDEN1)
    b1 = np.zeros(HIDDEN1, dtype=np.float32)
    w2 = init_w(HIDDEN1, HIDDEN2)
    b2 = np.zeros(HIDDEN2, dtype=np.float32)
    w3 = init_w(HIDDEN2, k)
    b3 = np.zeros(k, dtype=np.float32)
    params = [w1, b1, w2, b2, w3, b3]
    m = [np.zeros_like(p) for p in params]
    v = [np.zeros_like(p) for p in params]
    step = 0
    beta1, beta2, eps = 0.9, 0.999, 1e-8
    lr = LR

    def batch_float(rows):
        return rows.astype(np.float32) * np.float32(1.0 / 255.0)

    def forward(x):
        z1 = x @ w1 + b1
        a1 = np.maximum(z1, 0)
        z2 = a1 @ w2 + b2
        a2 = np.maximum(z2, 0)
        logits = a2 @ w3 + b3
        return z1, a1, z2, a2, logits

    def evaluate():
        correct = 0
        top5 = 0
        total = 0
        for start in range(0, len(x_val), 512):
            x = batch_float(x_val[start:start + 512])
            y = y_val[start:start + 512]
            _, _, _, _, logits = forward(x)
            order = np.argpartition(-logits, 5, axis=1)[:, :5]
            correct += int((logits.argmax(axis=1) == y).sum())
            top5 += int(sum(y[i] in order[i] for i in range(len(y))))
            total += len(y)
        return correct / total, top5 / total

    def save_model(top1, top5):
        header = {
            'version': 1,
            'inputSize': 784,
            'hiddenSizes': [HIDDEN1, HIDDEN2],
            'labels': labels,
            'validationAccuracy': top1,
            'validationTop5Accuracy': top5,
            'trainingSamples': int(len(x_train)),
            'validationSamples': int(len(x_val)),
            'dataset': 'Google Quick, Draw! Dataset numpy_bitmap (CC BY 4.0)',
        }
        header_bytes = json.dumps(header, separators=(',', ':')).encode('utf-8')
        with open(MODEL_OUT, 'wb') as file:
            file.write(b'QDM1')
            file.write(struct.pack('<I', len(header_bytes)))
            file.write(header_bytes)
            for arr in (w1, b1, w2, b2, w3, b3):
                file.write(np.ascontiguousarray(arr.astype('<f4')).tobytes())
        print(
            'saved model', MODEL_OUT, os.path.getsize(MODEL_OUT), 'bytes',
            'top1', top1, 'top5', top5, flush=True,
        )

    best_top1 = 0.0
    started = time.time()
    for epoch in range(1, epochs + 1):
        # Step decay keeps the final epochs settling instead of bouncing.
        if epoch == 8 or epoch == 11:
            lr *= 0.5
        perm = rng.permutation(len(x_train))
        epoch_loss = 0.0
        correct = 0
        batches = 0
        for start in range(0, len(perm), BATCH):
            batch_idx = perm[start:start + BATCH]
            x = batch_float(x_train[batch_idx])
            y = y_train[batch_idx]
            z1, a1, z2, a2, logits = forward(x)
            logits -= logits.max(axis=1, keepdims=True)
            exp_logits = np.exp(logits)
            probs = exp_logits / exp_logits.sum(axis=1, keepdims=True)
            n = len(y)
            loss = float(-np.log(probs[np.arange(n), y] + 1e-9).mean())
            epoch_loss += loss
            batches += 1
            correct += int((probs.argmax(axis=1) == y).sum())

            dlogits = probs
            dlogits[np.arange(n), y] -= 1.0
            dlogits /= n
            db3 = dlogits.sum(axis=0)
            dw3 = a2.T @ dlogits + WEIGHT_DECAY * w3
            da2 = dlogits @ w3.T
            dz2 = da2 * (z2 > 0)
            db2 = dz2.sum(axis=0)
            dw2 = a1.T @ dz2 + WEIGHT_DECAY * w2
            da1 = dz2 @ w2.T
            dz1 = da1 * (z1 > 0)
            db1 = dz1.sum(axis=0)
            dw1 = x.T @ dz1 + WEIGHT_DECAY * w1

            grads = [dw1, db1, dw2, db2, dw3, db3]
            step += 1
            bc1 = 1 - beta1 ** step
            bc2 = 1 - beta2 ** step
            for p, g, pm, pv in zip(params, grads, m, v):
                pm *= beta1
                pm += (1 - beta1) * g
                pv *= beta2
                pv += (1 - beta2) * (g * g)
                p -= np.float32(lr) * (pm / bc1) / (np.sqrt(pv / bc2) + eps)

        val_top1, val_top5 = evaluate()
        print(
            f'epoch {epoch:2d} loss {epoch_loss / max(1, batches):.4f} '
            f'train_top1 {correct / len(x_train):.4f} '
            f'val_top1 {val_top1:.4f} val_top5 {val_top5:.4f} '
            f'elapsed {time.time() - started:.1f}s',
            flush=True,
        )
        if val_top1 > best_top1:
            best_top1 = val_top1
            save_model(val_top1, val_top5)

    print('BEST VAL TOP1', best_top1, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--epochs', type=int, default=12)
    parser.add_argument(
        '--cache-dir',
        default=os.path.join(tempfile.gettempdir(), 'togetherdraw_quickdraw_cache'),
    )
    args = parser.parse_args()
    train(args.epochs, args.cache_dir)


if __name__ == '__main__':
    main()
