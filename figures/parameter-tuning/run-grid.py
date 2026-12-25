#!/usr/bin/env python3
"""Segment the coala image with every combination of parameters.

usage: run-grid.py <gf-segmentation> <experiment> <results> [jobs]

  gf-segmentation   program of the version to use
  experiment        lab/experiments/seg/coala of graph-flow, with the parameters
  results           folder for a folder for each combination, seeds.png and gc-seg.png
  jobs              segmentations to compute at the same time, default: 1

Combinations that already have a segmentation are skipped, so that a stopped run
can continue.
"""
import contextlib
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

THREADS = 2  # for each segmentation


def complete(image):
    return image.exists() and image.read_bytes().endswith(b"IEND\xaeB`\x82")


def main(program, experiment, results, jobs=1):
    sys.path.insert(0, f"{experiment}/instance-generator")
    import generator

    generator.APP_CONTOUR_CORRECTION = program
    generator.SCRIPT_FOLDER = experiment
    generator.OUTPUT_FOLDER = results
    generator.NUM_THREADS = THREADS

    def segment(combination):
        folder = Path(generator.resolve_output_folder(combination))
        if complete(folder / "corrected-seg.png"):
            return True
        folder.mkdir(parents=True, exist_ok=True)
        generator.exhaustive_gc_flow(combination)
        # The same for all the combinations
        for name in ("seeds.png", "gc-seg.png"):
            with contextlib.suppress(FileNotFoundError):
                os.replace(folder / name, f"{results}/{name}")
        return complete(folder / "corrected-seg.png")

    grid = [c for c in generator.combinations(generator.CONFIG_LIST) if generator.valid_combination(c)]
    start, missing = time.time(), 0
    with ThreadPoolExecutor(int(jobs)) as pool:
        for i, done in enumerate(pool.map(segment, grid), 1):
            missing += not done
            if i % 50 == 0 or i == len(grid):
                print(f"{i}/{len(grid)} combinations, {missing} without a result, "
                      f"{(time.time() - start) / 60:.0f} min", file=sys.stderr, flush=True)


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5):
        sys.exit(__doc__)
    main(*sys.argv[1:])
