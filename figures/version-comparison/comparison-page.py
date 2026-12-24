#!/usr/bin/env python3
"""Create the page that compares the figures of three versions of graph-flow with
the published ones. Called by compare-versions.sh.

usage: comparison-page.py <output> <published-csv>

  output         has <version>/report of coco-experiment.sh for each version,
                 v0.2.10/shapes of shapes.sh, and the published figures in published/
  published-csv  the CSV files of the published results
"""
import html
import shutil
import sys
from pathlib import Path

import cv2
import pandas as pd

GRABCUT, PUBLISHED, PREVIOUS, V029, NEW = "GrabCut", "published", "e1d0d69", "v0.2.9", "v0.2.10"
SHAPES = ("triangle", "square", "flower", "bean")
SEGMENTATIONS = {  # folder in the paper: image
    "sample-images/kite": 7784,
    "sample-images/moto": 102331,
    "sample-images/giraffe": 17031,
    "parameter-tuning/sheep_r5": 44699,
    "parameter-tuning/sheep_r3": 200000,  # image 44699 with radius 3
    "completion/cup": 2592,
    "completion/zebra": 54123,
    "completion/train": 135902,
    "completion/scissors": 161008,
    "tangent-profile/baseball": 123213,
}
EXTRA = 200000
SIGN_BUG = (52565, 6614, 51610, 85665, 154947)
CHANGE = 0.01  # smaller differences of IoU count as equal

PAGE = (Path(__file__).parent / "comparison-page.html").read_text()


def iou(precision, recall):
    return 1 / (1 / precision + 1 / recall - 1)


def read_scores(folder):
    """IoU, mean of precision and recall, and reductions for each image."""
    scores = pd.read_csv(folder / "precision-recall-metrics.csv", index_col="Id")
    contours = pd.read_csv(folder / "correction-report.csv", index_col="id")
    table = pd.DataFrame(index=scores.index)
    for name, column in (("gc", "gc"), ("data", "ccd"), ("nodata", "ccnd")):
        precision, recall = scores[f"{column}-Precision"], scores[f"{column}-Recall"]
        table[name] = iou(precision, recall)
        table[f"{name}-mean"] = (precision + recall) / 2
    for name in ("elastica", "inflection"):
        table[name] = 1 - contours[f"{name}-cc"] / contours[f"{name}-gc"]
    return table


class Page:
    def __init__(self, output, published_csv):
        self.output = output
        self.published = output / "published"
        self.scores = {v: read_scores(output / v / "report/data") for v in (PREVIOUS, V029, NEW)}
        self.scores[PUBLISHED] = read_scores(published_csv)
        self.ids = self.scores[PUBLISHED].index.drop(EXTRA, errors="ignore")

    def data(self, version, image_id):
        return self.output / version / "report/data" / str(image_id)

    def figure(self, source, caption):
        if not source.exists():
            return f'<figure class="none"><figcaption>{caption}<br>not available</figcaption></figure>'
        name = Path("images") / source.relative_to(self.output)
        (self.output / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, self.output / name)
        alt = html.escape(caption.replace("<br>", ", "))
        return (f'<figure><a href="{name}"><img loading="lazy" src="{name}" alt="{alt}"></a>'
                f"<figcaption>{caption}</figcaption></figure>")

    def row(self, title, figures, note="", details=""):
        note = f"<p>{note}</p>" if note else ""
        return (f'<section class="row"><h3>{title}</h3>{note}'
                f'<div class="figs n{len(figures)}">{"".join(figures)}</div>{details}</section>')

    def segmentation(self, version, image_id, name="corrected-seg-with-data", title=None):
        column = {"gc-seg": "gc", "corrected-seg-without-data": "nodata"}.get(name, "data")
        table = self.scores[version]
        score = f"<br>IoU {table.loc[image_id, column]:.3f}" if image_id in table.index else ""
        return self.figure(self.data(version, image_id) / f"{name}.png", (title or version) + score)

    def published_segmentation(self, folder, image_id, name="corrected-seg-with-data"):
        table = self.scores[PUBLISHED]
        column = "nodata" if "without" in name else "data"
        score = f"<br>IoU {table.loc[image_id, column]:.3f}" if image_id in table.index else ""
        return self.figure(self.published / "coco-experiment" / folder / f"{name}.png", "published" + score)

    def score_table(self):
        previous = self.scores[PREVIOUS].loc[self.ids]
        lines = []
        for title, version, column in (("GrabCut", NEW, "gc"), ("Published (2021)", PUBLISHED, "data"),
                                       ("Previous code", PREVIOUS, "data"), (V029, V029, "data"), (NEW, NEW, "data")):
            table = self.scores[version].loc[self.ids]
            change = table[column] - previous["data"]
            cells = [f"{table[column].mean():.3f}", f"{table[column].median():.3f}", f"{table[f'{column}-mean'].mean():.3f}"]
            cells += [(change > CHANGE).sum(), (change < -CHANGE).sum()] if title in (V029, NEW) else ["", ""]
            cells += ["", ""] if column == "gc" else [f"{table[c].median():.3f}" for c in ("elastica", "inflection")]
            lines.append(f'<tr><th scope="row">{title}</th>' + "".join(f"<td>{c}</td>" for c in cells) + "</tr>")
        return "\n".join(lines)

    def image_table(self):
        columns = [self.scores[NEW]["gc"]] + [self.scores[v]["data"] for v in (PUBLISHED, PREVIOUS, V029, NEW)]
        table = pd.concat(columns, axis=1).loc[self.ids]
        table["change"] = table.iloc[:, 4] - table.iloc[:, 2]
        return "\n".join(
            f'<tr><th scope="row">{i}</th>' + "".join(f"<td>{v:.3f}</td>" for v in values[:-1])
            + f"<td>{values[-1]:+.3f}</td></tr>"
            for i, *values in table.sort_values("change").itertuples())

    def box_plots(self):
        return "".join(self.row(title, [self.figure(self.published / f"coco-experiment/{name}.png", "published")]
                                + [self.figure(self.output / v / f"report/data/{name}.png", v) for v in (V029, NEW)])
                       for name, title in (("box-plot-mixed", "0.5 × (precision + recall)"),
                                           ("box-plot-correction", "Reduction with respect to GrabCut")))

    def shapes(self):
        rows = ""
        for folder, title in (("shape-flow/summaries-r8", "Shape flow, summaries-r8 (α = 1/64)"),
                              ("no-neighborhood-flow", "No-neighborhood flow"),
                              ("shape-flow/summaries-r32", "Shape flow, summaries-r32 (α = 0.000977)")):
            figures, identical = [], 0
            for shape in SHAPES:
                old, new = (f / folder / f"{shape}.png" for f in (self.published, self.output / NEW / "shapes"))
                a, b = (cv2.imread(str(f), cv2.IMREAD_UNCHANGED) for f in (old, new))
                same = a.shape == b.shape and bool((a == b).all())
                identical += same
                figures += [self.figure(old, f"{shape}, published"),
                            self.figure(new, f"{shape}, new" + (" (identical)" if same else ""))]
            rows += self.row(title, figures, "All four are identical to the published figures, pixel for pixel."
                             if identical == len(SHAPES) else f"{identical} of {len(SHAPES)} are identical to the published figures.")
        for name, title, note in (
                ("elastica", "Elastica plot", "The shapes are the same. The published curves were one iteration late: "
                 "the first step appeared at iteration 2 instead of 1."),
                ("bars", "Elastica bars", "The values are almost the same. The published ones were read one iteration too early.")):
            plot = f"shape-flow/plots/{name}.png"
            rows += self.row(title, [self.figure(self.published / plot, "published"),
                                     self.figure(self.output / NEW / "shapes" / plot, "new")], note)
        return rows

    def segmentations(self):
        rows = ""
        for folder, i in SEGMENTATIONS.items():
            without = [self.published_segmentation(folder, i, "corrected-seg-without-data")]
            without += [self.segmentation(v, i, "corrected-seg-without-data", t) for v, t in ((PREVIOUS, "previous code"), (NEW, "new"))]
            details = f'<details><summary>Without the data term</summary><div class="figs n3">{"".join(without)}</div></details>'
            rows += self.row(f"{folder.split('/')[1]} <small>{i if i != EXTRA else '44699, r = 3'}</small>", [
                self.segmentation(NEW, i, "gc-seg", GRABCUT), self.published_segmentation(folder, i),
                self.segmentation(PREVIOUS, i, title="previous code"), self.segmentation(NEW, i, title="new")], details=details)
        baseball = self.published / "coco-experiment/tangent-profile/baseball"
        return rows + self.row("Tangent profile, baseball", [
            self.figure(baseball / "tangent-profile-gc.png", "GrabCut, published"),
            self.figure(baseball / "tangent-profile-cc.png", "corrected, published"),
            self.figure(self.data(NEW, 123213) / "tangent-profile-cc.png", "corrected, new")])

    def sign_bug(self):
        return "".join(self.row(str(i), [self.segmentation(NEW, i, "gc-seg", GRABCUT),
                                         self.segmentation(PREVIOUS, i, title="previous code"),
                                         self.segmentation(V029, i), self.segmentation(NEW, i)]) for i in SIGN_BUG)

    def write(self):
        page = PAGE
        for name in ("score_table", "image_table", "box_plots", "shapes", "segmentations", "sign_bug"):
            page = page.replace(f"{{{{ {name} }}}}", getattr(self, name)())
        (self.output / "index.html").write_text(page.replace("{{ images }}", str(len(self.ids))))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    Page(*map(Path, sys.argv[1:])).write()
