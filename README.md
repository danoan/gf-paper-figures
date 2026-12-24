# gf-paper-figures

Scripts that create the figures and reports of the
[graph-flow](https://github.com/danoan/graph-flow) paper.

## Requirements

- Docker, ImageMagick and gnuplot
- Python packages: `pip install -r requirements.txt`
- For the COCO experiment, a folder with the
  [COCO 2017](https://cocodataset.org/#download) validation images in
  `images/` and the annotations in `annotations/instances_val2017.json`

Build the version of graph-flow you need. It runs in Docker:

```bash
dev/docker/build.sh v0.2.10
```

## COCO experiment

Segments 211 images, computes the scores and creates the figures of the paper:

```bash
figures/coco-experiment/coco-experiment.sh <coco-folder> val2017
```

The results are in `figures/coco-experiment/output`. The seeds were drawn by hand,
so their GrabCut results are saved in `figures/coco-experiment/inputs`.

To update the [report of the website](https://danoan.github.io/content/papers/graph-flow/reports/coco-experiment/)
with these results:

```bash
figures/coco-experiment/python-scripts/build-website-report.py \
  figures/coco-experiment/output/report \
  <coco-folder>/annotations/instances_val2017.json \
  <danoan.github.io>/content/papers/graph-flow/reports/coco-experiment
```

## Parameter tuning

Creates the [parameter-tuning report](https://danoan.github.io/content/papers/graph-flow/reports/parameter-tuning/)
of the website, with 3456 combinations of parameters for one image:

```bash
dev/docker/build.sh e1d0d69
figures/parameter-tuning/parameter-tuning.sh \
  <danoan.github.io>/content/papers/graph-flow/reports/parameter-tuning
```

Many combinations give the same segmentation, so the page only gets the different
images, as lossless WebP. All the results are in `figures/parameter-tuning/output`.

This is the code of June 2023, when the report was made. Later versions give other
segmentations. The report of the website was not made in Docker but with the
libraries of one computer. In a test of 8 combinations, 4 segmentations were
identical to the website and the others differed in 1% to 4% of the object.

## Comparison of versions

Compares the figures made with the code before v0.2.9, v0.2.9 and v0.2.10 with the
published ones. It needs the `gf-paper` repository next to this one:

```bash
figures/version-comparison/compare-versions.sh <coco-folder>
```

The page is `figures/version-comparison/output/index.html`. All the computations
take several hours, and continue where they stopped if the script runs again.
