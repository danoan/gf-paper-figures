#!/usr/bin/env python3
"""Save the GrabCut objects of the experiment as small images, and restore them.

usage: gc-objects.py save <objects> <inputs> <id>...
       gc-objects.py restore <inputs> <coco-images> <objects> <id>...

A GrabCut object is <objects>/<12-digit id>/gc-object.xml. It has the COCO image
and the result of the seeds that were drawn by hand. For each image, <inputs> has

  <12-digit id>-grabcut.png   labels of GrabCut: 0 background, 1 foreground,
                              2 probable background, 3 probable foreground
  <12-digit id>-seeds.png     strokes of the seeds, black elsewhere
"""
import sys
from pathlib import Path

import cv2
import numpy as np

FIELDS = ("grabCutMask", "segMask", "inputImage", "seeds")


def build(labels, strokes, image):
    seeds = np.where(strokes.any(axis=-1, keepdims=True), strokes, image)
    return labels, (labels & 1) * np.uint8(255), image, seeds


def read(path):
    file = cv2.FileStorage(str(path), cv2.FILE_STORAGE_READ)
    return [file.getNode(name).mat() for name in FIELDS]


def save(objects, inputs, ids):
    inputs.mkdir(parents=True, exist_ok=True)
    for i in ids:
        gc_object = read(objects / i / "gc-object.xml")
        labels, _, image, seeds = gc_object
        strokes = np.where((seeds != image).any(axis=-1, keepdims=True), seeds, 0).astype(np.uint8)
        if not all(np.array_equal(a, b) for a, b in zip(gc_object, build(labels, strokes, image))):
            sys.exit(f"{i}: the object cannot be restored from its images")
        cv2.imwrite(str(inputs / f"{i}-grabcut.png"), labels, [cv2.IMWRITE_PNG_COMPRESSION, 9])
        cv2.imwrite(str(inputs / f"{i}-seeds.png"), strokes, [cv2.IMWRITE_PNG_COMPRESSION, 9])


def restore(inputs, images, objects, ids):
    for i in ids:
        image = cv2.imread(str(images / f"{i}.jpg"))
        if image is None:
            sys.exit(f"{images / i}.jpg: image not found")
        labels = cv2.imread(str(inputs / f"{i}-grabcut.png"), cv2.IMREAD_GRAYSCALE)
        strokes = cv2.imread(str(inputs / f"{i}-seeds.png"))
        (objects / i).mkdir(parents=True, exist_ok=True)
        file = cv2.FileStorage(str(objects / i / "gc-object.xml"), cv2.FILE_STORAGE_WRITE)
        for name, value in zip(FIELDS, build(labels, strokes, image)):
            file.write(name, value)
        file.release()


if __name__ == "__main__":
    command, args = (sys.argv + [""])[1], sys.argv[2:]
    folders = {"save": 2, "restore": 3}.get(command)
    if folders is None or len(args) <= folders:
        sys.exit(__doc__)
    {"save": save, "restore": restore}[command](*map(Path, args[:folders]), [i.zfill(12) for i in args[folders:]])
