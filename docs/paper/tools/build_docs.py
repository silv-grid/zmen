"""Builds ZMEN_PROJECT_DOCUMENTATION.docx and ZMEN_TEST_CASES.docx by editing
copies of PILIPHONES.docx in place: paragraph formatting, numbering, tables
and page setup are inherited; only text and images change."""
import copy
import os
import sys

import docx
from docx.oxml.ns import qn
from docx.shared import Cm
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from zmen_content import DOC, TESTS  # noqa: E402

TEMPLATE = r"C:\Users\agers\Downloads\PILIPHONES.docx"
OUTDIR = r"C:\aaron\projects\elec3\zmen-docs-2026-10-28"
FIG = os.path.join(OUTDIR, "figures")
SHOT = os.path.join(OUTDIR, "screenshots")


# ------------------------------------------------------------------ helpers
def body_children(d):
    return list(d.element.body)


def para_text(p):
    return "".join(t.text or "" for t in p.iter(qn("w:t")))


def set_text(p, text):
    """Replace a paragraph's text, keeping the first run's formatting."""
    runs = p.findall(qn("w:r"))
    if not runs:
        r = docx.oxml.OxmlElement("w:r")
        ppr = p.find(qn("w:pPr"))
        if ppr is not None and ppr.find(qn("w:rPr")) is not None:
            r.append(copy.deepcopy(ppr.find(qn("w:rPr"))))
        p.append(r)
        runs = [r]
    first = runs[0]
    for r in runs[1:]:
        p.remove(r)
    for child in list(first):
        if child.tag != qn("w:rPr"):
            first.remove(child)
    t = docx.oxml.OxmlElement("w:t")
    t.set(qn("xml:space"), "preserve")
    t.text = text
    first.append(t)


def clone_after(anchor, template_el):
    new = copy.deepcopy(template_el)
    anchor.addnext(new)
    return new


def size_drawing(drawing, cx, cy):
    """Set every size an inline picture carries: the wp:extent and the
    shape's a:xfrm/a:ext. (a:extLst/a:ext is an unrelated extension element
    and must not be touched.)"""
    drawing.find(".//" + qn("wp:extent")).set("cx", str(int(cx)))
    drawing.find(".//" + qn("wp:extent")).set("cy", str(int(cy)))
    xfrm = drawing.find(".//" + qn("a:xfrm"))
    ext = xfrm.find(qn("a:ext"))
    ext.set("cx", str(int(cx)))
    ext.set("cy", str(int(cy)))
    for eff in drawing.iter(qn("wp:effectExtent")):
        for k in ("l", "t", "r", "b"):
            eff.set(k, "0")
    for src in drawing.iter(qn("a:srcRect")):
        src.getparent().remove(src)


def fit(path, width_cm=None, height_cm=None):
    im = Image.open(path)
    w, h = im.size
    if width_cm is not None:
        cx = Cm(width_cm)
        return int(cx), int(cx * h / w)
    cy = Cm(height_cm)
    return int(cy * w / h), int(cy)


def replace_image(d, p, path, width_cm=None, height_cm=None):
    """Point the paragraph's single drawing at a new picture, scaling to fit."""
    rid, _ = d.part.get_or_add_image(path)
    blip = p.find(".//" + qn("a:blip"))
    blip.set(qn("r:embed"), rid)
    cx, cy = fit(path, width_cm, height_cm)
    size_drawing(p.find(".//" + qn("w:drawing")), cx, cy)


def replace_nth_image(d, p, n, path, width_cm):
    """Swap the n-th picture in a paragraph that holds several (the cover)."""
    rid, _ = d.part.get_or_add_image(path)
    blips = p.findall(".//" + qn("a:blip"))
    blip = blips[n]
    blip.set(qn("r:embed"), rid)
    cx, cy = fit(path, width_cm=width_cm)
    pic = blip
    while pic.tag != qn("w:drawing"):
        pic = pic.getparent()
    size_drawing(pic, cx, cy)


def fix_cover(d, b):
    """Seal and ZMEN mark at the same size with a gap between them."""
    logo = os.path.join(FIG, "zmen_logo.png")
    src = Image.open(os.path.join(FIG, "zmen_logo_raw.png")).convert("RGBA")
    canvas = Image.new("RGBA", (960, 960), (0, 0, 0, 0))
    inner = src.resize((760, 760), Image.LANCZOS)
    canvas.paste(inner, (100, 100), inner)
    canvas.save(logo)
    p = b[8]
    runs = [r for r in p.findall(qn("w:r")) if r.find(".//" + qn("w:drawing")) is not None]
    # blip order is not visual order in this template: blips[0] is the old app
    # icon (right-hand picture), blips[1] the university seal.
    replace_nth_image(d, p, 0, logo, 3.1)
    seal = p.findall(".//" + qn("a:blip"))[1]
    while seal.tag != qn("w:drawing"):
        seal = seal.getparent()
    size_drawing(seal, Cm(3.1), Cm(3.1))
    spacer = docx.oxml.OxmlElement("w:r")
    rpr = runs[0].find(qn("w:rPr"))
    if rpr is not None:
        spacer.append(copy.deepcopy(rpr))
    t = docx.oxml.OxmlElement("w:t")
    t.set(qn("xml:space"), "preserve")
    t.text = "      "
    spacer.append(t)
    runs[0].addnext(spacer)


def keep_with_next(p):
    ppr = p.find(qn("w:pPr"))
    if ppr is not None and ppr.find(qn("w:keepNext")) is None:
        ppr.insert(0, docx.oxml.OxmlElement("w:keepNext"))


def page_break_before(p):
    ppr = p.find(qn("w:pPr"))
    if ppr is None:
        ppr = docx.oxml.OxmlElement("w:pPr")
        p.insert(0, ppr)
    if ppr.find(qn("w:pageBreakBefore")) is None:
        ppr.insert(0, docx.oxml.OxmlElement("w:pageBreakBefore"))


def build_grid(d, grid, shots):
    """Uniform 2-column grid: one picture per cell, rows never split."""
    rows = grid.findall(qn("w:tr"))
    model_row = copy.deepcopy(rows[0])
    for r in rows:
        grid.remove(r)
    # a cell paragraph that holds a drawing, to clone into every cell
    model_para = None
    for c in model_row.findall(qn("w:tc")):
        p = c.find(qn("w:p"))
        if p is not None and p.find(".//" + qn("w:drawing")) is not None:
            model_para = copy.deepcopy(p)
            break
    # tighten the paragraph: no spacing, centred
    ppr = model_para.find(qn("w:pPr"))
    for tag in ("w:spacing", "w:tabs"):
        for el in ppr.findall(qn(tag)):
            ppr.remove(el)
    sp = docx.oxml.OxmlElement("w:spacing")
    sp.set(qn("w:before"), "0"); sp.set(qn("w:after"), "0"); sp.set(qn("w:line"), "240"); sp.set(qn("w:lineRule"), "auto")
    ppr.insert(0, sp)
    # cell margins on the table
    tblpr = grid.find(qn("w:tblPr"))
    for el in tblpr.findall(qn("w:tblCellMar")):
        tblpr.remove(el)
    mar = docx.oxml.OxmlElement("w:tblCellMar")
    for side, val in (("top", "120"), ("left", "100"), ("bottom", "120"), ("right", "100")):
        e = docx.oxml.OxmlElement("w:" + side); e.set(qn("w:w"), val); e.set(qn("w:type"), "dxa"); mar.append(e)
    tblpr.append(mar)
    for el in tblpr.findall(qn("w:tblInd")):
        tblpr.remove(el)
    jc = docx.oxml.OxmlElement("w:jc"); jc.set(qn("w:val"), "center")
    tblpr.append(jc)
    grid_el = grid.find(qn("w:tblGrid"))
    for gc in grid_el.findall(qn("w:gridCol")):
        gc.set(qn("w:w"), "3260")
    for c in model_row.findall(qn("w:tc")):
        tcw = c.find(qn("w:tcPr")).find(qn("w:tcW"))
        tcw.set(qn("w:w"), "3260"); tcw.set(qn("w:type"), "dxa")
    for i in range(0, len(shots), 2):
        row = copy.deepcopy(model_row)
        trpr = row.find(qn("w:trPr"))
        if trpr is None:
            trpr = docx.oxml.OxmlElement("w:trPr"); row.insert(0, trpr)
        if trpr.find(qn("w:cantSplit")) is None:
            trpr.append(docx.oxml.OxmlElement("w:cantSplit"))
        cells = row.findall(qn("w:tc"))
        for c, shot in zip(cells, shots[i:i + 2] + [None]):
            for p in c.findall(qn("w:p")):
                c.remove(p)
            tcpr = c.find(qn("w:tcPr"))
            if tcpr is not None and tcpr.find(qn("w:vAlign")) is None:
                va = docx.oxml.OxmlElement("w:vAlign"); va.set(qn("w:val"), "center"); tcpr.append(va)
            p = copy.deepcopy(model_para)
            if shot is None:
                for dr in p.findall(".//" + qn("w:drawing")):
                    dr.getparent().getparent().remove(dr.getparent())
                c.append(p)
                continue
            c.append(p)
            src = os.path.join(SHOT, shot)
            tmp = os.path.join(SHOT, "_crop_" + shot)
            crop_to_phone(src, tmp)
            replace_image(d, p, tmp, height_cm=9.6)
        grid.append(row)


def crop_to_phone(src, dst, height=852):
    im = Image.open(src)
    if im.height > height:
        im = im.crop((0, 0, im.width, height))
    im.save(dst)


def remove(el):
    el.getparent().remove(el)


# -------------------------------------------------------------- the builds
def build_documentation():
    d = docx.Document(TEMPLATE)
    b = body_children(d)

    # cover
    set_text(b[0], DOC["title"])
    set_text(b[15], DOC["author1"])
    set_text(b[16], DOC["author2"])
    set_text(b[17], DOC["section"])
    set_text(b[20], DOC["year"])
    fix_cover(d, b)

    # I. project overview
    set_text(b[24], DOC["overview"][0])
    set_text(b[26], DOC["overview"][1])
    set_text(b[28], DOC["overview"][2])

    # II. personas
    set_text(b[32], DOC["personas_intro"])
    idx = 34
    for persona in DOC["personas"]:
        set_text(b[idx], persona["title"])
        for k, line in enumerate(persona["lines"]):
            set_text(b[idx + 1 + k], line)
        idx += 5
    set_text(b[49], DOC["personas_outro"])

    # III. wireframes: 11 triplets exist at 53..85; add more by cloning the last
    set_text(b[52], DOC["wireframes_intro"])
    triplets = [(b[53 + 3 * i], b[54 + 3 * i], b[55 + 3 * i]) for i in range(11)]
    anchor = b[85]
    for _ in range(len(DOC["figures"]) - 11):
        img = clone_after(anchor, b[53])
        cap = clone_after(img, b[54])
        desc = clone_after(cap, b[55])
        triplets.append((img, cap, desc))
        anchor = desc
    for n, ((img, cap, desc), fig) in enumerate(zip(triplets, DOC["figures"]), start=1):
        replace_image(d, img, os.path.join(FIG, fig["file"]), width_cm=4.3)
        set_text(cap, f"Figure {n}. {fig['caption']}")
        set_text(desc, fig["text"])
    n_fig = len(DOC["figures"])

    # IV. architecture
    set_text(b[88], DOC["arch_intro"])
    replace_image(d, b[89], os.path.join(FIG, "fig_architecture.png"), width_cm=15.0)
    set_text(b[90], f"Figure {n_fig + 1}. System Architecture")
    set_text(b[91], DOC["arch_text"])
    for k, line in enumerate(DOC["decisions"]):
        set_text(b[93 + k], line)

    # V. data schema
    set_text(b[101], DOC["schema_intro"])
    replace_image(d, b[107], os.path.join(FIG, "fig_schema.png"), width_cm=14.3)
    set_text(b[108], f"Figure {n_fig + 2}. Database Schema")
    set_text(b[109], DOC["schema_text"])

    # VI. setup
    s = DOC["setup"]
    set_text(b[114], s["requirements"])
    set_text(b[116], s["install"][0]); set_text(b[117], s["install"][1]); set_text(b[118], s["install"][2])
    set_text(b[120], s["firebase_text"])
    for k, line in enumerate(s["firebase_cmds"]):      # 5 lines at 121..125
        set_text(b[121 + k], line)
    set_text(b[126], s["firebase_text2"])
    set_text(b[127], s["firebase_deploy"])
    set_text(b[128], s["server_heading"])
    set_text(b[129], s["server_text"])
    set_text(b[131], s["run"][0]); set_text(b[132], s["run"][1])
    set_text(b[134], s["first_use"][0]); set_text(b[135], s["first_use"][1])
    set_text(b[137], s["testing"][0]); set_text(b[138], s["testing"][1])
    set_text(b[140], s["security"])
    set_text(b[142], s["completion"])

    for i in (22, 30, 51, 87, 92, 100, 111, 113, 115, 119, 128, 130, 133, 136, 139, 157):
        keep_with_next(b[i])
    for img, cap, _ in triplets:
        keep_with_next(img)
    keep_with_next(b[89]); keep_with_next(b[90]); keep_with_next(b[107]); keep_with_next(b[108])

    # VII. test cases section is a separate document: drop it here
    for i in range(144, 152):
        remove(b[i])

    # screenshots grid, starting on a fresh page
    page_break_before(b[152])
    build_grid(d, b[153], DOC["screenshots"])
    set_text(b[155], DOC["screenshots_text"])

    # references
    refs = DOC["references"]
    ref_paras = [b[158 + i] for i in range(10)]
    anchor = ref_paras[-1]
    while len(ref_paras) < len(refs):
        anchor = clone_after(anchor, ref_paras[0])
        ref_paras.append(anchor)
    for p, text in zip(ref_paras, refs):
        set_text(p, text)
    for p in ref_paras[len(refs):]:
        remove(p)

    out = os.path.join(OUTDIR, "ZMEN_PROJECT_DOCUMENTATION.docx")
    d.save(out)
    return out


def build_test_cases():
    d = docx.Document(TEMPLATE)
    b = body_children(d)
    set_text(b[0], TESTS["title"])
    set_text(b[15], DOC["author1"])
    set_text(b[16], DOC["author2"])
    set_text(b[17], DOC["section"])
    set_text(b[20], DOC["year"])
    fix_cover(d, b)

    set_text(b[146], TESTS["intro"])
    tbl = b[148]
    rows = tbl.findall(qn("w:tr"))
    header, data_model = rows[0], rows[1]
    for r in rows[1:]:
        remove(r)
    anchor = header
    for case in TESTS["cases"]:
        r = copy.deepcopy(data_model)
        anchor.addnext(r)
        anchor = r
        for c, val in zip(r.findall(qn("w:tc")), case):
            set_text(c.find(qn("w:p")), val)
    set_text(b[150], TESTS["outro"])

    # references cited by the test document
    refs = TESTS["references"]
    ref_paras = [b[158 + i] for i in range(10)]
    for p, text in zip(ref_paras, refs):
        set_text(p, text)
    for p in ref_paras[len(refs):]:
        remove(p)

    # keep: cover 0..21, test cases 144..151, references 157..; drop the rest
    keep = set(range(0, 22)) | set(range(144, 152)) | set(range(156, 168))
    for i, el in enumerate(b):
        if i not in keep and el.tag != qn("w:sectPr"):
            remove(el)

    out = os.path.join(OUTDIR, "ZMEN_TEST_CASES.docx")
    d.save(out)
    return out


if __name__ == "__main__":
    print(build_documentation())
    print(build_test_cases())
