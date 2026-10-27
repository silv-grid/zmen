"""Draws the ZMEN wireframes and diagrams in the same low-fidelity style as
the PILIPHONES template (black outlines on white, Century Gothic text)."""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = r"C:\aaron\projects\elec3\zmen-docs-2026-10-28\figures"
os.makedirs(OUT, exist_ok=True)
REG = r"C:\Windows\Fonts\GOTHIC.TTF"
BOLD = r"C:\Windows\Fonts\GOTHICB.TTF"


def F(size, bold=False):
    return ImageFont.truetype(BOLD if bold else REG, size)


# ---------------------------------------------------------------- wireframes
W, H = 470, 880           # same proportions as the template's 5.2 x 9.9 cm
PAD = 46                  # inner margin inside the phone frame
LINE = 2


class Wire:
    def __init__(self):
        self.im = Image.new("RGB", (W, H), "white")
        self.d = ImageDraw.Draw(self.im)
        self.d.rounded_rectangle([12, 12, W - 12, H - 12], radius=48, outline="black", width=3)
        self.y = 60

    # --- primitives
    def text(self, s, size=15, bold=False, center=False, dy=0, x=None, color="black"):
        f = F(size, bold)
        w = self.d.textlength(s, font=f)
        if center:
            x = (W - w) / 2
        elif x is None:
            x = PAD
        self.d.text((x, self.y + dy), s, font=f, fill=color)
        self.y += size + 8 + dy

    def gap(self, n=10):
        self.y += n

    def box(self, h, label=None, x1=PAD, x2=W - PAD, radius=10, fill=None, label_size=14, bold=False, cross=False):
        self.d.rounded_rectangle([x1, self.y, x2, self.y + h], radius=radius, outline="black", width=LINE, fill=fill)
        if cross:
            self.d.line([x1, self.y, x2, self.y + h], fill="black", width=1)
            self.d.line([x2, self.y, x1, self.y + h], fill="black", width=1)
        if label:
            f = F(label_size, bold)
            w = self.d.textlength(label, font=f)
            color = "white" if fill == "black" else "black"
            self.d.text(((x1 + x2 - w) / 2, self.y + (h - label_size) / 2 - 2), label, font=f, fill=color)
        self.y += h + 12

    def input(self, label):
        self.box(44, label, radius=12, label_size=14)

    def button(self, label, primary=True):
        self.box(46, label, radius=23, fill="black" if primary else None, label_size=15, bold=True)

    def image(self, h, x1=PAD, x2=W - PAD):
        self.box(h, x1=x1, x2=x2, radius=4, cross=True)

    def card(self, title, lines=(), h=None, badge=None, title_size=15):
        lh = 20
        h = h or (18 + title_size + 10 + lh * len(lines))
        top = self.y
        self.d.rounded_rectangle([PAD, top, W - PAD, top + h], radius=14, outline="black", width=LINE)
        f = F(title_size, True)
        self.d.text((PAD + 16, top + 14), title, font=f, fill="black")
        if badge:
            fb = F(11)
            bw = self.d.textlength(badge, font=fb) + 16
            self.d.rounded_rectangle([W - PAD - 16 - bw, top + 14, W - PAD - 16, top + 34], radius=10, outline="black", width=1)
            self.d.text((W - PAD - 16 - bw + 8, top + 17), badge, font=fb, fill="black")
        yy = top + 14 + title_size + 10
        for ln in lines:
            self.d.text((PAD + 16, yy), ln, font=F(13), fill="black")
            yy += lh
        self.y = top + h + 12

    def row(self, left, right=None, size=14, bold=False):
        f = F(size, bold)
        self.d.text((PAD + 8, self.y), left, font=f, fill="black")
        if right:
            fr = F(size, True)
            w = self.d.textlength(right, font=fr)
            self.d.text((W - PAD - 8 - w, self.y), right, font=fr, fill="black")
        self.y += size + 12

    def listitem(self, title, sub=None, chevron=True):
        h = 60 if sub else 48
        top = self.y
        self.d.rounded_rectangle([PAD, top, W - PAD, top + h], radius=12, outline="black", width=LINE)
        self.d.rounded_rectangle([PAD + 12, top + h / 2 - 12, PAD + 36, top + h / 2 + 12], radius=6, outline="black", width=1)
        self.d.text((PAD + 48, top + (12 if sub else 15)), title, font=F(14, True), fill="black")
        if sub:
            self.d.text((PAD + 48, top + 33), sub, font=F(11), fill="black")
        if chevron:
            cx = W - PAD - 22
            cy = top + h / 2
            self.d.line([cx - 4, cy - 7, cx + 3, cy, cx - 4, cy + 7], fill="black", width=2)
        self.y = top + h + 10

    def chips(self, labels, selected=0):
        x = PAD
        f = F(12)
        for i, l in enumerate(labels):
            w = self.d.textlength(l, font=f) + 24
            fill = "black" if i == selected else None
            self.d.rounded_rectangle([x, self.y, x + w, self.y + 28], radius=14, outline="black", width=1, fill=fill)
            self.d.text((x + 12, self.y + 6), l, font=f, fill="white" if fill else "black")
            x += w + 8
        self.y += 40

    def tabbar(self, active=0):
        y0 = H - 92
        self.d.line([14, y0, W - 14, y0], fill="black", width=1)
        labels = ["Home", "History", "", "Care", "Settings"]
        step = (W - 40) / 5
        for i, l in enumerate(labels):
            cx = 20 + step * i + step / 2
            if i == 2:
                self.d.ellipse([cx - 24, y0 - 24, cx + 24, y0 + 24], outline="black", width=2, fill="black")
                self.d.text((cx - 13, y0 - 8), "Test", font=F(12, True), fill="white")
                continue
            self.d.rounded_rectangle([cx - 11, y0 + 14, cx + 11, y0 + 36], radius=5, outline="black", width=2 if i == active else 1)
            f = F(11, i == active)
            w = self.d.textlength(l, font=f)
            self.d.text((cx - w / 2, y0 + 42), l, font=f, fill="black")

    def progress(self, step):
        x = PAD
        seg = (W - 2 * PAD - 16) / 3
        for i in range(3):
            fill = "black" if i < step else None
            self.d.rounded_rectangle([x, self.y, x + seg, self.y + 6], radius=3, outline="black", width=1, fill=fill)
            x += seg + 8
        self.y += 24

    def topbar(self, title, back=True, close=False):
        if close:
            self.d.line([PAD, 40, PAD + 14, 54], fill="black", width=2)
            self.d.line([PAD + 14, 40, PAD, 54], fill="black", width=2)
        elif back:
            self.d.line([PAD + 12, 40, PAD, 48, PAD + 12, 56], fill="black", width=2)
        self.d.text((PAD + (28 if back or close else 0), 36), title, font=F(20, True), fill="black")
        self.d.line([14, 76, W - 14, 76], fill="black", width=1)
        self.y = 96

    def logo(self):
        self.d.rounded_rectangle([W / 2 - 70, self.y, W / 2 - 30, self.y + 40], radius=10, outline="black", width=2, fill="black")
        self.d.text((W / 2 - 60, self.y + 6), "Z", font=F(24, True), fill="white")
        self.d.text((W / 2 - 18, self.y + 2), "ZMEN", font=F(30, True), fill="black")
        self.y += 64

    def save(self, name):
        self.im.save(os.path.join(OUT, name + ".png"))


def wf_login():
    w = Wire(); w.y = 250
    w.logo(); w.gap(10)
    w.input("Email Address"); w.input("Password"); w.gap(6)
    w.button("Log In"); w.gap(2)
    w.text("Do not have an account yet?", 12, center=True); w.gap(4)
    w.button("Sign Up", primary=False)
    w.save("wf01_login")


def wf_signup():
    w = Wire(); w.y = 150
    w.logo(); w.gap(10)
    for l in ("Username", "Email Address", "Password", "Confirm Password"):
        w.text(l, 12, bold=True); w.input("")
    w.gap(6); w.button("Sign Up"); w.gap(2)
    w.text("Already have an account?", 12, center=True); w.gap(4)
    w.button("Log In", primary=False)
    w.save("wf02_signup")


def wf_verify():
    w = Wire(); w.y = 150
    w.d.ellipse([W / 2 - 60, w.y, W / 2 + 60, w.y + 120], outline="black", width=2)
    w.d.rounded_rectangle([W / 2 - 32, w.y + 40, W / 2 + 32, w.y + 84], radius=4, outline="black", width=2)
    w.d.line([W / 2 - 32, w.y + 40, W / 2, w.y + 66, W / 2 + 32, w.y + 40], fill="black", width=2)
    w.y += 150
    w.text("Verify your email", 24, bold=True, center=True); w.gap(6)
    w.text("Open the link in the email we sent", 13, center=True)
    w.text("to user@email.com. This page", 13, center=True)
    w.text("continues on its own.", 13, center=True); w.gap(20)
    w.button("Open my email app"); w.gap(4)
    w.text("Resend email", 14, bold=True, center=True)
    w.y = H - 70
    w.text("Use a different email?   Sign out", 12, center=True)
    w.save("wf03_verify_email")


def wf_home():
    w = Wire(); w.y = 40
    w.d.ellipse([PAD, w.y, PAD + 44, w.y + 44], outline="black", width=2)
    w.d.text((PAD + 56, w.y), "Good Morning,", font=F(18, True), fill="black")
    w.d.text((PAD + 56, w.y + 24), "Username", font=F(13), fill="black")
    w.y += 60
    w.text("October 28", 13, center=True)
    x = PAD; step = (W - 2 * PAD) / 7
    for i, dname in enumerate("SMTWTFS"):
        cx = x + step * i + step / 2
        w.d.text((cx - 4, w.y), dname, font=F(11), fill="black")
        if i == 3:
            w.d.ellipse([cx - 15, w.y + 16, cx + 15, w.y + 46], fill="black")
            w.d.text((cx - 9, w.y + 23), "28", font=F(13, True), fill="white")
        else:
            w.d.text((cx - 8, w.y + 23), str(25 + i), font=F(13), fill="black")
    w.y += 62
    w.text("Last Check:", 13, center=True)
    w.text("1", 40, bold=True, center=True)
    w.text("day ago", 12, center=True); w.gap(4)
    half = (W - 2 * PAD - 10) / 2
    top = w.y
    w.d.rounded_rectangle([PAD, top, PAD + half, top + 54], radius=14, fill="black")
    w.d.text((PAD + 16, top + 10), "Test Now", font=F(14, True), fill="white")
    w.d.text((PAD + 16, top + 30), "Guided analysis", font=F(10), fill="white")
    w.d.rounded_rectangle([PAD + half + 10, top, W - PAD, top + 54], radius=14, outline="black", width=1)
    w.d.text((PAD + half + 26, top + 10), "Buy Testing Kit", font=F(14, True), fill="gray")
    w.d.text((PAD + half + 26, top + 30), "Coming soon", font=F(10), fill="gray")
    w.y = top + 66
    w.listitem("Consult a Doctor", "Get a Doctor Referral based on your results")
    w.row("History", "View all >", 16, True)
    w.card("pH Level Trend", ["WHO Lower Reference: >= 7.2"], h=120, badge="7.4  Normal")
    w.d.line([PAD + 20, w.y - 30, PAD + 100, w.y - 45, PAD + 180, w.y - 25, PAD + 260, w.y - 60, PAD + 340, w.y - 40], fill="black", width=2)
    w.card("Sperm Concentration", ["WHO Lower Reference: >= 16 M/mL"], h=120, badge="42 M/mL")
    w.d.line([PAD + 20, w.y - 35, PAD + 100, w.y - 40, PAD + 180, w.y - 50, PAD + 260, w.y - 25, PAD + 340, w.y - 70], fill="black", width=2)
    w.tabbar(0)
    w.save("wf04_home")


def wf_reminders():
    w = Wire(); w.topbar("Test")
    w.box(24, "PRE-TEST PROTOCOL", x2=PAD + 150, radius=12, label_size=10)
    w.text("Before You Begin", 24, bold=True)
    w.text("Ensure accurate screening by reviewing", 12)
    w.text("these standard pre-test preparation steps.", 12); w.gap(4)
    w.card("Abstinence Window", ["Refrain from ejaculation for 2 to 5 days", "prior to sample collection."], badge="Critical")
    w.card("Clean Collection", ["Collect the entire sample directly into", "the sterile specimen container."], badge="Step 1")
    w.card("Liquefaction Time", ["Allow the sample to liquefy for 15-30", "minutes before strip immersion."], badge="15-30m")
    w.card("Lighting & Environment", ["Prepare a flat surface with neutral", "white lighting."], badge="Optical")
    w.d.ellipse([PAD, w.y, PAD + 22, w.y + 22], outline="black", width=2)
    w.d.text((PAD + 32, w.y + 2), "I confirm I meet the abstinence period and", font=F(11), fill="black")
    w.d.text((PAD + 32, w.y + 16), "have my kit ready.", font=F(11), fill="black")
    w.y += 40
    w.button("I'm Ready to Start")
    w.save("wf05_before_you_begin")


def wf_capture(name, step, title, lines, note=None):
    w = Wire(); w.topbar("", close=True); w.y = 90
    w.progress(step)
    w.card(title, lines, title_size=16)
    w.image(330)
    half = (W - 2 * PAD - 10) / 2
    top = w.y
    w.d.rounded_rectangle([PAD, top, PAD + half, top + 46], radius=23, fill="black")
    w.d.text((PAD + half / 2 - 28, top + 14), "Capture", font=F(14, True), fill="white")
    w.d.rounded_rectangle([PAD + half + 10, top, W - PAD, top + 46], radius=23, outline="black", width=2)
    w.d.text((PAD + half + 10 + half / 2 - 24, top + 14), "Gallery", font=F(14, True), fill="black")
    w.y = top + 58
    w.box(36, "Card Guide Help", radius=18, label_size=12)
    w.save(name)


def wf_viscosity():
    w = Wire(); w.topbar("", close=True); w.y = 90
    w.progress(3)
    w.card("Viscosity", ["The viscosity of semen, influenced by", "prostatic fluid, can change due to", "prostate diseases like BPH."], title_size=16)
    top = w.y
    w.d.rounded_rectangle([PAD, top, W - PAD, top + 300], radius=14, outline="black", width=2)
    w.d.polygon([(W / 2, top + 100), (W / 2 - 16, top + 130), (W / 2 + 16, top + 130)], outline="black", fill="black")
    w.d.text((W / 2 - 46, top + 150), "Viscosity (45)", font=F(13, True), fill="black")
    w.d.line([PAD + 40, top + 190, W - PAD - 40, top + 190], fill="black", width=3)
    w.d.ellipse([PAD + 40 + 0.45 * (W - 2 * PAD - 80) - 12, top + 178, PAD + 40 + 0.45 * (W - 2 * PAD - 80) + 12, top + 202], fill="black")
    w.d.text((PAD + 40, top + 205), "0", font=F(11), fill="black")
    w.d.text((W - PAD - 58, top + 205), "100", font=F(11), fill="black")
    w.y = top + 316
    w.button("Finish Test")
    w.button("Skip This Step", primary=False)
    w.save("wf08_viscosity")


def wf_report():
    w = Wire(); w.topbar("Reports")
    w.text("Wednesday, Oct 28, 2026  -  1:27 AM", 13, bold=True)
    w.card("Normal Screening Result", ["The screening model found no sign of", "BPH in this sample. Biomarkers are", "compared with WHO 2021 values below."], badge="Normal")
    w.text("Biomarker Breakdown", 20, bold=True)
    w.text("WHO 2021 Clinical Reference Standard", 11); w.gap(2)
    w.card("pH Level", ["Reference: >= 7.2", "7.2 pH Units"], badge="Normal", h=118)
    w.d.line([PAD + 16, w.y - 30, W - PAD - 16, w.y - 30], fill="black", width=4)
    w.card("Sperm Concentration", ["Lower limit: >= 16 M/mL", "61 Million / mL"], badge="Normal", h=118)
    w.d.line([PAD + 16, w.y - 30, W - PAD - 16, w.y - 30], fill="black", width=4)
    w.card("Viscosity", ["45 / 100  (manual reading)"], h=70)
    w.text("Screening support only, not a diagnosis.", 11, center=True); w.gap(4)
    w.button("Find Nearby Urologists & Clinics")
    w.button("Back to Home", primary=False)
    w.save("wf09_report")


def wf_history():
    w = Wire(); w.topbar("History")
    w.row("Thu, Oct 1   [TODAY]", None, 14, True)
    w.card("9:14 AM", ["pH Level                                7.4", "Sperm count                     42 M/mL", "Viscosity                    Not recorded", "", "                                   View report >"], badge="Normal")
    w.row("Tue, Sep 29", None, 14, True)
    w.card("8:02 PM", ["pH Level                                8.1", "Sperm count                     12 M/mL", "Viscosity                                 40", "", "                                   View report >"], badge="BPH Flagged")
    w.row("Sat, Sep 12", None, 14, True)
    w.card("10:30 AM", ["pH Level                                7.3", "Sperm count                     28 M/mL", "Viscosity                                 35", "", "                                   View report >"], badge="Normal")
    w.text("Screening support only, not a diagnosis.", 10, center=True)
    w.tabbar(1)
    w.save("wf10_history")


def wf_care():
    w = Wire(); w.topbar("Find A Hospital", back=False)
    w.input("Search facility name...")
    w.chips(["All Nearby", "Urology", "General Hospital", "Fert.."])
    top = w.y
    w.d.rounded_rectangle([PAD, top, W - PAD, top + 190], radius=14, outline="black", width=2)
    w.d.text((PAD + 14, top + 12), "Map (OpenStreetMap)", font=F(11), fill="black")
    for (px, py) in [(W / 2, top + 95), (PAD + 90, top + 130), (W - PAD - 80, top + 70)]:
        w.d.ellipse([px - 8, py - 8, px + 8, py + 8], outline="black", width=2, fill="black" if px == W / 2 else None)
    w.d.text((PAD + 14, top + 170), "(c) OpenStreetMap contributors", font=F(9), fill="black")
    w.y = top + 204
    w.row("Nearby Centers", "8 found  -  Sorted by distance", 16, True)
    w.card("Sample General Hospital", ["2.4 km  -  Hospital", "", "   [ Call ]            [ Directions ]"], h=96)
    w.card("Sample Doctor's Office", ["4.2 km  -  Doctor", "", "             [ Directions ]"], h=96)
    w.tabbar(3)
    w.save("wf11_find_hospital")


def wf_settings():
    w = Wire(); w.topbar("Account Settings", back=False)
    top = w.y
    w.d.rounded_rectangle([PAD, top, W - PAD, top + 110], radius=14, outline="black", width=2)
    w.d.ellipse([PAD + 16, top + 16, PAD + 72, top + 72], outline="black", width=2)
    w.d.text((PAD + 34, top + 30), "U", font=F(22, True), fill="black")
    w.d.text((PAD + 90, top + 22), "Username", font=F(16, True), fill="black")
    w.d.text((PAD + 90, top + 46), "username@example.com", font=F(11), fill="black")
    w.d.text((W - PAD - 110, top + 82), "Edit Profile  >", font=F(12, True), fill="black")
    w.y = top + 126
    w.text("CARE & SERVICES", 11, bold=True)
    w.listitem("Find a Hospital & Clinics", "Search clinics and hospitals nearby")
    w.text("RESOURCES & SUPPORT", 11, bold=True)
    w.listitem("Help & Testing Guide", "How to test and read your results")
    w.text("LEGAL & SECURITY", 11, bold=True)
    w.listitem("Privacy & Terms", "Scan photos are analyzed, not stored")
    w.gap(6)
    w.button("Log Out", primary=False)
    w.tabbar(4)
    w.save("wf12_account_settings")


def wf_edit_profile():
    w = Wire(); w.topbar("Edit Profile")
    w.d.ellipse([W / 2 - 36, w.y, W / 2 + 36, w.y + 72], outline="black", width=2)
    w.d.text((W / 2 - 20, w.y + 22), "JD", font=F(22, True), fill="black")
    w.y += 84
    w.text("Choose avatar", 13, bold=True, center=True); w.gap(6)
    for l, v in (("Username", "Juan Dela Cruz"), ("Email Address", "juandcruz@email.com  (read-only)"), ("Age", "35"), ("Address", "Malolos, Bulacan")):
        w.text(l, 12, bold=True); w.input(v)
    w.gap(8)
    w.button("Save Changes")
    w.text("Cancel", 14, bold=True, center=True)
    w.save("wf13_edit_profile")


def wf_help():
    w = Wire(); w.topbar("Help & Testing Guide")
    w.text("How to prepare, take each test and read", 12)
    w.text("your report. Tap a topic to open it.", 12); w.gap(6)
    w.card("Before you begin", ["1. Refrain from ejaculation for 2 to 5 days.", "2. Collect the entire sample into the", "    sterile container provided in your kit.", "3. Let the sample liquefy for 15-30 min.", "4. Prepare a flat, neutral-lit surface.", "5. Confirm the checklist, then start."], badge="^")
    for t in ("Testing pH", "The semen sample photo", "Viscosity", "Reading your results", "Tips for clear photos", "Finding a hospital or doctor"):
        w.listitem(t)
    w.save("wf14_help")


def wf_privacy():
    w = Wire(); w.topbar("Privacy And Terms")
    w.box(24, "LEGAL", x2=PAD + 70, radius=12, label_size=10)
    w.text("Privacy Policy & Terms of", 20, bold=True)
    w.text("Service", 20, bold=True)
    w.text("Last updated: October 2026", 11); w.gap(4)
    w.card("Key Privacy Highlights", ["Scan photos are analyzed, not stored.", "Photos go to the ZMEN AI server, which", "returns numbers and keeps nothing.", "", "Only numbers are saved: pH, sperm", "concentration, viscosity, the result and", "which values were outside range."], h=190)
    w.card("1. Scope and Medical Disclaimer", ["ZMEN is a screening support tool. It is", "not a diagnosis and cannot replace a", "clinician."], h=100)
    w.card("2. Data We Collect", ["Account email and name, test numbers,", "and an approximate location for the map."], h=80)
    w.y = H - 110
    w.button("Return")
    w.save("wf15_privacy_terms")


# ----------------------------------------------------------------- diagrams
def diagram_architecture():
    im = Image.new("RGB", (1300, 900), "white")
    d = ImageDraw.Draw(im)

    def box(x1, y1, x2, y2, title=None, inner=(), bold_title=True):
        d.rectangle([x1, y1, x2, y2], outline="black", width=2)
        if title:
            d.text((x1 + 20, y1 + 16), title, font=F(20, bold_title), fill="black")
        n = len(inner)
        if n:
            gap = 20
            iw = (x2 - x1 - 40 - gap * (n - 1)) / n
            for i, lab in enumerate(inner):
                ix1 = x1 + 20 + i * (iw + gap)
                d.rectangle([ix1, y1 + 58, ix1 + iw, y1 + 118], outline="black", width=2)
                f = F(17)
                tw = d.textlength(lab, font=f)
                d.text((ix1 + (iw - tw) / 2, y1 + 78), lab, font=f, fill="black")

    def arrow(x1, y1, x2, y2):
        d.line([x1, y1, x2, y2], fill="black", width=2)
        if x1 == x2:
            d.polygon([(x2, y2), (x2 - 8, y2 - 14), (x2 + 8, y2 - 14)], fill="black")
        else:
            d.polygon([(x2, y2), (x2 - 14, y2 - 8), (x2 - 14, y2 + 8)], fill="black")

    L, R = 25, 800
    box(L, 25, R, 165, "Presentation", ["Screens (18)", "Shared widgets and theme"])
    arrow(412, 165, 412, 220)
    box(L, 220, R, 360, "Navigation and flow state", ["AuthGate, MainShell (tabs)", "TestFlowState (3 phases)"])
    arrow(412, 360, 412, 415)
    box(L, 415, R, 555, "Domain logic", ["WHO 2021 reference checks", "Facility relevance and filters"])
    arrow(412, 555, 412, 610)
    box(L, 610, R, 750, "Data layer", ["Repositories", "AiClient and services"])

    # right-hand external services
    box(900, 25, 1275, 215, "Firebase (cloud)")
    for i, lab in enumerate(["Firebase Authentication", "Cloud Firestore"]):
        y = 85 + i * 65
        d.rectangle([920, y, 1255, y + 50], outline="black", width=2)
        tw = d.textlength(lab, font=F(17))
        d.text((920 + (335 - tw) / 2, y + 14), lab, font=F(17), fill="black")
    box(900, 300, 1275, 555, "AI server (FastAPI)")
    for i, lab in enumerate(["POST /zmen-pro/detect-ph/", "POST /zmen-pro/sperm-count/", "POST /zmen-pro/predict/"]):
        y = 360 + i * 65
        d.rectangle([920, y, 1255, y + 50], outline="black", width=2)
        tw = d.textlength(lab, font=F(17))
        d.text((920 + (335 - tw) / 2, y + 14), lab, font=F(17), fill="black")
    box(900, 640, 1275, 875, "OpenStreetMap")
    for i, lab in enumerate(["Overpass API (facilities)", "Nominatim (reverse geocode)", "Tile server (map)"]):
        y = 700 + i * 55
        d.rectangle([920, y, 1255, y + 42], outline="black", width=2)
        tw = d.textlength(lab, font=F(17))
        d.text((920 + (335 - tw) / 2, y + 10), lab, font=F(17), fill="black")

    # arrows from data layer to the three services
    d.line([R, 680, 850, 680], fill="black", width=2)
    d.line([850, 120, 850, 760], fill="black", width=2)
    arrow(850, 120, 900, 120)
    arrow(850, 427, 900, 427)
    arrow(850, 760, 900, 760)
    im.save(os.path.join(OUT, "fig_architecture.png"))


def diagram_schema():
    im = Image.new("RGB", (1240, 860), "white")
    d = ImageDraw.Draw(im)

    def entity(x, y, w, title, fields):
        h = 44 + 26 * len(fields) + 12
        d.rectangle([x, y, x + w, y + h], outline="black", width=2)
        d.line([x, y + 44, x + w, y + 44], fill="black", width=2)
        f = F(19, True)
        tw = d.textlength(title, font=f)
        d.text((x + (w - tw) / 2, y + 10), title, font=f, fill="black")
        yy = y + 54
        for name, tag in fields:
            bold = tag in ("PK", "PK, FK", "FK")
            d.text((x + 16, yy), name, font=F(16, bold), fill="black")
            if tag:
                tw = d.textlength(tag, font=F(13))
                d.text((x + w - 16 - tw, yy + 3), tag, font=F(13), fill="black")
            yy += 26
        return (x, y, x + w, y + h)

    users = entity(430, 25, 360, "users", [("uid", "PK"), ("email", ""), ("displayName", ""), ("age (optional, text)", ""), ("address (optional)", ""), ("avatarId (optional, char-01..12)", ""), ("createdAt", ""), ("updatedAt", "")])
    pa = entity(25, 400, 420, "pro_assessments", [("id", "PK"), ("assessmentType", ""), ("classificationResult", ""), ("phLevel", ""), ("spermConcentration", ""), ("viscosity (null = skipped)", ""), ("abnormalCount", ""), ("abnormalParameters[]", ""), ("scoringVersion (pro-assessment-v1)", ""), ("createdAt", "")])
    hi = entity(795, 400, 420, "history", [("id", "PK"), ("entryType", ""), ("title", ""), ("result", ""), ("resultBadge (low/high/unknown)", ""), ("sourceCollection", ""), ("sourceId", "FK"), ("phLevel", ""), ("spermConcentration", ""), ("viscosity", ""), ("createdAt", "")])
    auth = entity(25, 25, 330, "Firebase Authentication", [("uid (identity)", ""), ("email / password", ""), ("emailVerified", "")])

    # relationships
    f = F(14)
    # auth -> users
    d.line([355, 120, 430, 120], fill="black", width=2)
    d.text((362, 96), "1", font=f, fill="black"); d.text((412, 96), "1", font=f, fill="black")
    d.text((352, 126), "identifies", font=f, fill="black")
    # users -> pro_assessments
    d.line([610, users[3], 610, 330, 235, 330, 235, 400], fill="black", width=2)
    d.text((618, users[3] + 6), "1", font=f, fill="black"); d.text((243, 376), "0..*", font=f, fill="black")
    d.text((330, 306), "owns (subcollection)", font=f, fill="black")
    # users -> history
    d.line([610, 330, 1005, 330, 1005, 400], fill="black", width=2)
    d.text((1013, 376), "0..*", font=f, fill="black")
    d.text((700, 306), "owns (subcollection)", font=f, fill="black")
    # history -> pro_assessments
    d.line([795, 650, 445, 650], fill="black", width=2)
    d.text((755, 628), "1", font=f, fill="black"); d.text((455, 628), "1", font=f, fill="black")
    d.text((520, 656), "sourceId points to assessment", font=f, fill="black")
    im.save(os.path.join(OUT, "fig_schema.png"))


if __name__ == "__main__":
    wf_login(); wf_signup(); wf_verify(); wf_home(); wf_reminders()
    wf_capture("wf06_ph_strip", 1, "pH Strip Scan", ["Dip the pH strip into the specimen for", "1 second, tap off excess liquid, and place", "it on the calibration card under bright,", "even lighting."])
    wf_capture("wf07_semen_image", 2, "Semen Image Processing", ["Photograph the sample through the USB", "microscope. The image is analyzed on the", "ZMEN AI server and only the numbers", "are kept."])
    wf_viscosity(); wf_report(); wf_history(); wf_care(); wf_settings(); wf_edit_profile(); wf_help(); wf_privacy()
    diagram_architecture(); diagram_schema()
    print(sorted(os.listdir(OUT)))
