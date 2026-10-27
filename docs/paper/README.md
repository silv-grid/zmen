# Project paper: documentation and test cases

The two documents the course requires, in the format of the reference paper
(cover, Project Overview, Target User Personas, UI Wireframes, System
Architecture, Data Schema, Setup Instructions, Screenshots, References;
Test Cases as its own document).

| File | What it is |
|---|---|
| `ZMEN_PROJECT_DOCUMENTATION.docx` / `.pdf` | Project documentation, 23 pages |
| `ZMEN_TEST_CASES.docx` / `.pdf` | 40 test cases, 5 pages |
| `figures/` | Low-fidelity wireframes (`wf*.png`), architecture and schema diagrams, the cover logo |
| `screenshots/` | Screens rendered from the current app with real fonts |
| `tools/` | The scripts that generate everything above |

Every on-screen label, flow and schema field in the text was checked against
`apps/mobile/lib`, `firebase/firestore.rules` and `services/ai-server` as of
`dd00aa9` (merge of `feat/ui-map`).

## Regenerating

The documents are built by editing copies of the reference `.docx` in place, so
fonts, numbering and page setup come from that file and only text and pictures
change. You need the reference file (`PILIPHONES.docx`) and a Python 3 venv
with `python-docx` and `pillow`.

```bash
pip install python-docx pillow
# in tools/: set TEMPLATE, OUTDIR, FIG and SHOT at the top of build_docs.py /
# gen_figures.py to your paths, then
python gen_figures.py     # wireframes + diagrams -> figures/
python build_docs.py      # -> ZMEN_PROJECT_DOCUMENTATION.docx, ZMEN_TEST_CASES.docx
```

Text lives in `tools/zmen_content.py`; edit it there, not in the `.docx`.
Export the PDFs from Word (File > Save As > PDF) after building.

Screenshots come from the app's golden harness:

```bash
cd apps/mobile
flutter test test/screens_golden_test.dart --update-goldens --run-skipped
# copy test/goldens/*.png into docs/paper/screenshots, then
git checkout -- test/goldens
```
