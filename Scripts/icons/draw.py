"""Draws Kestrel OS's own app icons and saves them as PNG.

The look since 5.2 is "stained glass": solid, colorful shapes behind a pane of
frosted glass that blurs what it covers, on a deep background with soft light.
Every picture is an original drawing made for Kestrel OS from simple shapes.

usage: python3 Scripts/icons/draw.py <output folder>
Needs: pip install resvg-py pillow. Writes KArt-<app>.png and
KArt-<app>-fg.png (the same art on a clear background, for the Dark style).
"""
import io, math, os, sys
from PIL import Image, ImageDraw
import resvg_py

SIZE = 360  # pixels of the saved pictures

# ---- shapes ---------------------------------------------------------------
def rect(x, y, w, h, r): return f'M{x+r} {y}H{x+w-r}A{r} {r} 0 0 1 {x+w} {y+r}V{y+h-r}A{r} {r} 0 0 1 {x+w-r} {y+h}H{x+r}A{r} {r} 0 0 1 {x} {y+h-r}V{y+r}A{r} {r} 0 0 1 {x+r} {y}Z'
def circle(x, y, r): return f'M{x-r} {y}A{r} {r} 0 1 0 {x+r} {y}A{r} {r} 0 1 0 {x-r} {y}Z'
def star(cx, cy, r, k=.17):
    a = r*k
    return f'M{cx} {cy-r}Q{cx+a} {cy-a} {cx+r} {cy}Q{cx+a} {cy+a} {cx} {cy+r}Q{cx-a} {cy+a} {cx-r} {cy}Q{cx-a} {cy-a} {cx} {cy-r}Z'
def poly(cx, cy, r, n, start=-90):
    return 'M' + 'L'.join(f'{cx+r*math.cos(math.radians(start+i*360/n)):.1f} {cy+r*math.sin(math.radians(start+i*360/n)):.1f}' for i in range(n)) + 'Z'
def gear(cx, cy, outer, inner, teeth, width=.5):
    p = []; step = 360/teeth
    for i in range(teeth):
        a = i*step-90
        for off, r in ((-step*width/2*1.18, inner), (-step*width/2*.82, outer), (step*width/2*.82, outer), (step*width/2*1.18, inner)):
            t = math.radians(a+off); p.append(f'{cx+r*math.cos(t):.1f} {cy+r*math.sin(t):.1f}')
    return 'M' + 'L'.join(p) + 'Z'

class Icon:
    """Collects a picture's layers. `n` makes ids unique."""
    def __init__(self, *background): self.bg, self.defs, self.solid, self.top, self.panes, self.n = background, [], [], [], [], 0
    def _id(self): self.n += 1; return f'i{self.n}'
    def grad(self, a, b, angle=90):
        i = self._id(); t = math.radians(angle); x, y = math.cos(t)/2, math.sin(t)/2
        self.defs.append(f'<linearGradient id="{i}" x1="{.5-x:.3f}" y1="{.5-y:.3f}" x2="{.5+x:.3f}" y2="{.5+y:.3f}"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>')
        return f'url(#{i})'
    def _shape(self, d, colors, angle, extra):
        fill = self.grad(*colors, angle) if isinstance(colors, tuple) else colors
        rim = self.grad('rgba(255,255,255,.75)', 'rgba(255,255,255,0)')
        return f'<g {extra}><path d="{d}" fill="{fill}" fill-rule="evenodd"/><path d="{d}" fill="none" stroke="{rim}" stroke-width="5" opacity=".7"/></g>'
    def back(self, d, colors, angle=90, extra=''):
        """A solid shape behind the glass."""
        self.solid.append(self._shape(d, colors, angle, extra)); return self
    def line(self, d, color, width, layer='top', extra=''):
        c = self.grad(*color) if isinstance(color, tuple) else color
        (self.top if layer == 'top' else self.solid).append(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'); return self
    def pane(self, d, tint=.30, extra='', color='#ffffff', blur=34):
        """A pane of frosted glass over everything solid so far."""
        c, r, f = self._id(), self.grad('rgba(255,255,255,.95)', 'rgba(255,255,255,.18)', 60), self.grad(f'rgba(255,255,255,{tint+.22:.2f})', f'rgba(255,255,255,{tint-.06:.2f})', 70)
        self.defs.append(f'<clipPath id="{c}"><path d="{d}" clip-rule="evenodd" {extra}/></clipPath>')
        self.panes.append((c, blur, f'<path d="{d}" fill="{f}" fill-rule="evenodd" {extra}/>', f'<path d="{d}" fill="none" stroke="{r}" stroke-width="7" {extra}/>', d, extra)); return self
    def front(self, d, colors='#ffffff', angle=90, extra=''):
        """A solid shape on the glass."""
        fill = self.grad(*colors, angle) if isinstance(colors, tuple) else colors
        self.top.append(f'<path d="{d}" fill="{fill}" fill-rule="evenodd" {extra}/>'); return self
    def svg(self, full):
        b = self.bg
        light = '<radialGradient id="g1" cx=".18" cy=".04" r=".85"><stop offset="0" stop-color="#fff" stop-opacity=".42"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient><radialGradient id="g2" cx=".95" cy="1.02" r=".8"><stop offset="0" stop-color="%s" stop-opacity=".95"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (b[2], b[2])
        base = f'<linearGradient id="bg" x1="0" y1="0" x2=".55" y2="1"><stop offset="0" stop-color="{b[0]}"/><stop offset="1" stop-color="{b[1]}"/></linearGradient>'
        shadows = '<filter id="sh" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="22" stdDeviation="24" flood-color="#000" flood-opacity=".30"/></filter><filter id="sm" x="-30%" y="-30%" width="160%" height="170%"><feDropShadow dx="0" dy="8" stdDeviation="9" flood-color="#000" flood-opacity=".24"/></filter>'
        ground = '<rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#g2)"/><rect width="1024" height="1024" fill="url(#g1)"/>' if full else ''
        solid = f'<g filter="url(#sh)">{"".join(self.solid)}</g>'
        glass = ''
        for clip, blur, fill, rim, d, extra in self.panes:
            self.defs.append(f'<filter id="b{clip}" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB"><feGaussianBlur stdDeviation="{blur}"/><feColorMatrix type="saturate" values="1.35"/></filter>')
            behind = ground + ''.join(self.solid)
            glass += f'<path d="{d}" fill="#000" fill-opacity=".20" fill-rule="evenodd" {extra} filter="url(#sh)" clip-path="none"/>' if full else ''
            glass += f'<g clip-path="url(#{clip})"><g filter="url(#b{clip})">{behind}</g></g>{fill}{rim}'
        top = f'<g filter="url(#sm)">{"".join(self.top)}</g>'
        return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><defs>{base}{light}{shadows}{"".join(self.defs)}</defs>{ground}{solid}{glass}{top}</svg>'

W, INK = '#ffffff', '#1c2440'
SUN, SEA, ROSE, LEAF, SKY, PLUM = ('#ffe07a', '#ff9a1f'), ('#7df0e0', '#12a6c4'), ('#ff9bb0', '#ee2f63'), ('#a8f59a', '#1fae6a'), ('#9fd8ff', '#2b7cf6'), ('#d0a8ff', '#7a3df0')
I = {}

# ---- the apps -------------------------------------------------------------
def apps():
    i = Icon('#2fd3ee', '#2b3fe0', '#1a1470')
    i.back(rect(210, 170, 400, 400, 120), SUN, extra='transform="rotate(-10 410 370)"').back(rect(470, 330, 360, 360, 110), ROSE, extra='transform="rotate(12 650 510)"')
    i.pane(rect(236, 330, 520, 500, 130))
    for n, (x, y) in enumerate(((380, 490), (612, 490), (380, 680), (612, 680))): i.front(rect(x-66, y-60, 132, 120, 42), W if n != 3 else SUN)
    return i
def perch():
    i = Icon('#ffb24d', '#c2399a', '#3b1a8c')
    i.line('M130 742C330 700 650 716 900 660', ('#a96a42', '#5d3320'), 60, 'solid').back('M690 700C726 610 800 566 890 566C882 652 806 718 690 700Z', LEAF)
    i.back('M560 690L690 900L600 930L470 720Z', ('#6f8fc4', '#2c4173'))
    i.back('M352 236C486 176 628 244 660 388C694 548 676 672 604 756C510 806 388 772 338 676C294 588 308 512 318 440C280 428 262 404 254 380C278 300 304 262 352 236Z', ('#fff6e4', '#f0cf9f'))
    i.pane('M452 356C590 366 676 520 646 746C560 800 500 700 470 610C446 530 440 440 452 356Z', .22, blur=26)
    i.front('M352 236C486 176 628 244 660 388C560 414 500 366 420 356C372 350 330 330 292 306C306 274 324 250 352 236Z', ('#7e9ac9', '#3a5384'))
    for x, y in ((520, 480), (580, 540), (540, 590), (600, 640), (560, 690)): i.front(circle(x, y, 14), '#8c3d1c')
    i.front('M292 306C274 330 262 354 254 380C222 376 196 398 196 440C234 436 280 436 314 430C340 402 342 352 318 326Z', SUN)
    i.front(circle(394, 322, 34), INK).front(circle(405, 311, 11))
    return i
def settings():
    i = Icon('#8fa2c8', '#3a4666', '#141b33')
    i.back(gear(512, 512, 392, 312, 10), ('#dbe4f7', '#8fa0c4'))
    i.pane(circle(512, 512, 252), .30)
    i.front(circle(512, 512, 112), SUN).front(circle(512, 512, 44), ('#7a4a10', '#4a2b07'))
    return i
def heart(cx, cy, s): return f'M{cx} {cy+.95*s}C{cx-1.5*s} {cy+.1*s} {cx-1.15*s} {cy-.95*s} {cx-.52*s} {cy-.9*s}C{cx-.22*s} {cy-.88*s} {cx-.06*s} {cy-.7*s} {cx} {cy-.5*s}C{cx+.06*s} {cy-.7*s} {cx+.22*s} {cy-.88*s} {cx+.52*s} {cy-.9*s}C{cx+1.15*s} {cy-.95*s} {cx+1.5*s} {cy+.1*s} {cx} {cy+.95*s}Z'
def credits():
    i = Icon('#ff8d8d', '#c9184f', '#5a0a45')
    i.back(heart(640, 420, 268), SUN, extra='transform="rotate(12 640 420)"')
    i.pane(heart(450, 560, 330), .34, 'transform="rotate(-8 450 560)"')
    i.line('M276 520C276 444 320 402 380 396', W, 34)
    return i
def files():
    i = Icon('#5cc0ff', '#1b55e2', '#0d1f7a')
    i.back('M176 316a70 70 0 0 1 70-70h180c34 0 52 14 68 40l24 38h260a70 70 0 0 1 70 70v330H176Z', ('#ffd36b', '#ff9414'))
    i.back(rect(300, 296, 430, 330, 34), ('#ffffff', '#dfe9ff'), extra='transform="rotate(-5 515 460)"')
    i.pane('M150 520c-6-44 24-78 68-78h588c44 0 74 34 68 78l-34 236c-6 42-36 68-78 68H262c-42 0-72-26-78-68Z', .30)
    i.front(rect(412, 690, 200, 40, 20))
    return i
def photos():
    i = Icon('#ffb457', '#ec3f86', '#5d1a86')
    i.back(rect(330, 176, 480, 480, 90), PLUM, extra='transform="rotate(12 570 416)"')
    i.pane(rect(190, 280, 600, 552, 110), .34)
    i.front(circle(628, 440, 62), SUN)
    i.front('M230 744L412 500C428 478 456 478 472 500L600 676L650 612C666 592 690 592 706 612L752 676V722A68 68 0 0 1 684 792H300C262 792 236 774 230 744Z')
    return i
def camera():
    i = Icon('#9aa9c9', '#39435f', '#10162b')
    i.back(rect(372, 206, 280, 190, 64), ('#ffffff', '#cdd8ee')).back(rect(150, 300, 724, 500, 130), ('#ff8d5c', '#e8432f'))
    i.pane(circle(512, 556, 236), .34)
    i.front(circle(512, 556, 150), ('#33427a', '#0c1230')).front(circle(512, 556, 84), ('#5f7dff', '#241c78')).front(circle(462, 506, 34)).front(circle(778, 396, 30), SUN)
    return i
def music():
    i = Icon('#ff7a59', '#d01561', '#4b0a63')
    i.back(circle(440, 560, 318), ('#3a2456', '#140b26'))
    for r in (262, 214, 168): i.line(circle(440, 560, r), 'rgba(255,255,255,.18)', 7, 'solid')
    i.back(circle(440, 560, 112), SUN)
    i.pane('M596 214c0-34 24-52 56-44l158 40c28 8 42 26 42 54v62c0 30-22 46-52 38l-112-30v344c0 76-60 128-140 128s-138-46-138-112 58-116 138-116c18 0 34 2 48 8Z', .42, blur=26)
    return i
def browser():
    i = Icon('#4fd0ff', '#1b5cf0', '#150f78')
    i.back(circle(470, 560, 300), SEA)
    i.line('M170 560H770M470 260C330 420 330 700 470 860M470 260C610 420 610 700 470 860', 'rgba(255,255,255,.55)', 16, 'solid')
    i.pane('M872 176C888 160 872 142 850 150L214 408C176 424 178 474 216 486L470 558L556 812C568 850 618 852 634 814Z', .46, blur=22)
    i.front('M872 176L470 558L556 812C568 850 618 852 634 814L880 168Z', ('rgba(255,255,255,.95)', 'rgba(205,226,255,.85)'))
    return i
def notes():
    i = Icon('#ffe56e', '#ff9f1c', '#d1490f')
    i.back(rect(214, 176, 560, 640, 92), ('#ffffff', '#fff0cf'))
    for y, w in ((372, 360), (476, 400), (580, 300)): i.back(rect(300, y, w, 38, 19), '#f1b04a')
    i.pane('M768 380l96 96c22 22 22 48 2 68L572 838c-10 10-20 14-32 18l-132 34c-24 6-42-12-36-36l34-132c4-12 8-22 18-32l276-310c20-22 46-22 68 0Z', .42, blur=20)
    i.front('M768 380l96 96c22 22 22 48 2 68L572 838c-6 6-10 9-16 14L424 712c4-6 6-8 10-12l276-310c20-22 46-22 68 0Z', ('rgba(90,170,255,.80)', 'rgba(44,96,240,.90)'))
    i.front('M424 712l132 132c-6 4-10 6-16 8l-132 34c-24 6-42-12-36-36l34-122c4-6 10-10 18-16Z', ('#ff8a5c', '#e8432f'))
    return i
def tick(x, y, s): return f'M{x-s} {y}l{s*.75} {s*.75}l{s*1.3} {-s*1.5}'
def reminders():
    i = Icon('#74b6ff', '#4a45ea', '#22106e')
    i.back(circle(316, 330, 128), LEAF).back(circle(316, 690, 128), ROSE)
    i.pane(rect(236, 196, 600, 632, 120), .30)
    for y, w in ((340, 300), (512, 340), (684, 240)): i.front(rect(456, y-23, w, 46, 23))
    i.line(tick(346, 344, 42), W, 40).line(tick(346, 516, 42), W, 40).line(circle(346, 684, 40), W, 24)
    return i
def calendar():
    i = Icon('#ff8a70', '#e2264f', '#6b0c4c')
    i.back(rect(196, 210, 632, 330, 120), ('#ffffff', '#ffd9d2'))
    i.back(rect(330, 146, 60, 170, 30), SUN).back(rect(634, 146, 60, 170, 30), SUN)
    i.pane(rect(196, 366, 632, 466, 120), .34)
    for r in range(2):
        for c in range(4): i.front(rect(268+c*130, 460+r*150, 96, 96, 34), SUN if (r, c) == (1, 2) else W)
    return i
def clock():
    i = Icon('#5f78e8', '#232a70', '#0a0c33')
    i.back(circle(512, 512, 360), ('#ffffff', '#c8d3f7'))
    i.pane(circle(512, 512, 286), .10, color='#000')
    i.front(circle(512, 512, 276), ('rgba(28,36,84,.82)', 'rgba(10,14,46,.92)'))
    for k in range(12): i.front(rect(500, 262, 24, 60 if k % 3 == 0 else 32, 12), W if k % 3 == 0 else 'rgba(255,255,255,.55)', extra=f'transform="rotate({k*30} 512 512)"')
    i.line('M512 512L400 404', W, 44).line('M512 512L664 392', W, 30).line('M512 560V700', '#ff8a3d', 18).front(circle(512, 512, 36), SUN)
    return i
def weather():
    i = Icon('#4cbcff', '#2563e8', '#1a1a86')
    i.back(circle(620, 388, 184), ('#fff09a', '#ffa21a'))
    for k in range(8): i.line('M620 152V124', '#ffd257', 40, 'solid', f'transform="rotate({k*45} 620 388)"')
    i.pane('M316 800a176 176 0 0 1-18-351a232 232 0 0 1 444-40a200 200 0 0 1 38 391Z', .46)
    return i
def calculator():
    i = Icon('#ffbf5a', '#f0581c', '#8c1a2c')
    i.back(rect(224, 142, 576, 740, 140), ('#4a5a92', '#1b2247'))
    i.pane(rect(286, 206, 452, 190, 66), .30)
    i.front(rect(560, 270, 120, 62, 24))
    for n, (o, c) in enumerate((('+', SUN), ('-', W), ('x', W), ('=', LEAF))):
        x, y = 286+(n % 2)*240, 438+(n//2)*204; cx, cy = x+106, y+90; k = INK if c == W else W
        i.front(rect(x, y, 212, 180, 64), c)
        i.line({'+': f'M{cx-42} {cy}h84M{cx} {cy-42}v84', '-': f'M{cx-42} {cy}h84', 'x': f'M{cx-32} {cy-32}l64 64M{cx+32} {cy-32}l-64 64', '=': f'M{cx-42} {cy-22}h84M{cx-42} {cy+22}h84'}[o], k, 28)
    return i
def maps():
    i = Icon('#86ecaa', '#0f9a9c', '#0b3a78')
    i.back('M156 330L390 246L634 330L868 246V716L634 800L390 716L156 800Z', ('#f7fbe8', '#bfe9c4')).back('M156 590C320 500 420 640 560 600S780 470 868 520V716L634 800L390 716L156 800Z', SKY)
    i.line('M156 450C330 380 400 520 540 440S760 350 868 400', '#ffc02e', 44, 'solid')
    i.pane('M620 716C536 592 444 510 444 386a176 176 0 0 1 352 0C796 510 704 592 620 716Z', .30, blur=20)
    i.front('M620 716C536 592 444 510 444 386a176 176 0 0 1 352 0C796 510 704 592 620 716Z', ('rgba(255,96,120,.88)', 'rgba(224,28,84,.92)')).front(circle(620, 384, 74))
    return i
def translate():
    i = Icon('#4aa8ff', '#3a36c8', '#1b0c66')
    i.back('M516 396H770a110 110 0 0 1 110 110v200a110 110 0 0 1-110 110l24 96L650 816H516a110 110 0 0 1-110-110V506a110 110 0 0 1 110-110Z', SUN)
    i.pane('M254 160H560a120 120 0 0 1 120 120v220a120 120 0 0 1-120 120H430L268 730L286 620H254A120 120 0 0 1 134 500V280A120 120 0 0 1 254 160Z', .36)
    i.line('M300 500L407 262L514 500M336 420H478', W, 50)
    i.line('M716 552v28M620 600h196M780 604C760 684 712 730 636 760M664 612C690 688 740 734 806 760', INK, 28)
    return i
def assistant():
    i = Icon('#6d8bff', '#b13fe0', '#4a0f8c')
    i.back(circle(420, 600, 250), SEA).back(circle(640, 420, 200), ROSE)
    i.pane(star(480, 540, 384), .50, blur=30)
    i.front(star(780, 262, 156), SUN)
    return i
def studio():
    i = Icon('#ff9d5c', '#8c3df0', '#2c0f86')
    i.back(circle(350, 380, 180), ROSE).back(circle(590, 330, 150), SUN).back(circle(330, 640, 160), SEA)
    i.pane('M478 176C262 176 134 332 134 530S282 870 478 870C590 870 594 794 566 728C536 662 578 612 654 612H738C834 612 886 546 870 458C846 288 690 176 478 176Z', .34, blur=26)
    for x, y, r, c in ((306, 470, 58, ROSE), (432, 336, 58, SUN), (600, 336, 58, LEAF), (306, 644, 58, SKY), (730, 440, 50, PLUM)): i.front(circle(x, y, r), c)
    return i
def journal():
    i = Icon('#c78dff', '#d8399a', '#4b1289')
    i.back(rect(250, 156, 580, 700, 90), ('#ffffff', '#ead8ff'))
    i.back('M206 250a92 92 0 0 1 92-92h380a92 92 0 0 1 92 92v522a92 92 0 0 1-92 92H298a92 92 0 0 1-92-92Z', ('#7a52e8', '#35208c'))
    i.pane(rect(356, 280, 330, 210, 60), .30)
    i.front(rect(410, 340, 222, 32, 16)).front(rect(410, 404, 150, 32, 16), 'rgba(255,255,255,.7)')
    i.front('M560 620h112v290l-56-52l-56 52Z', SUN).front(rect(270, 158, 28, 706, 0), 'rgba(0,0,0,.25)')
    return i
def memos():
    i = Icon('#ff7d63', '#c01246', '#3f0634')
    i.line('M300 456v56a212 212 0 0 0 424 0v-56M512 728v100M390 850h244', ('#ffd36b', '#ff9414'), 56, 'solid')
    i.pane(rect(380, 138, 264, 500, 132), .46)
    for y in (270, 346, 422): i.front(rect(446, y, 132, 34, 17))
    return i
def preview():
    i = Icon('#9be2ff', '#3f7fe0', '#1c2f8c')
    i.back('M244 146h340l200 200v420a92 92 0 0 1-92 92H244a92 92 0 0 1-92-92V238a92 92 0 0 1 92-92Z', ('#ffffff', '#d6e7ff')).back('M584 146l200 200H660a76 76 0 0 1-76-76Z', SKY)
    for y, w in ((330, 250), (424, 380), (518, 250)): i.back(rect(244, y, w, 40, 20), '#a9c4ea')
    i.line('M760 788L862 890', ('#ff9a5c', '#e8432f'), 90, 'solid')
    i.pane(circle(610, 636, 210), .36, blur=20)
    i.line('M492 610C500 556 540 516 594 508', W, 30)
    return i
def toolbox():
    i = Icon('#ffc14d', '#ec5a1c', '#83183a')
    i.line('M356 330v-46a80 80 0 0 1 80-80h152a80 80 0 0 1 80 80v46', ('#50608f', '#262f58'), 62, 'solid')
    i.back(rect(146, 318, 732, 500, 120), ('#ff6d5e', '#c61d43'))
    i.pane(rect(146, 318, 732, 220, 110), .34)
    i.front(rect(286, 470, 96, 140, 40)).front(rect(642, 470, 96, 140, 40)).front(rect(432, 668, 160, 40, 20), 'rgba(255,255,255,.75)')
    return i
def tinker():
    i = Icon('#7a6cff', '#3a1fb0', '#120a4a')
    for y, x, c in ((310, 650, SUN), (512, 370, ROSE), (714, 590, SEA)):
        i.line(f'M196 {y}H828', 'rgba(255,255,255,.28)', 52, 'solid').line(f'M196 {y}H{x}', c, 52, 'solid')
    for y, x in ((310, 650), (512, 370), (714, 590)): i.pane(circle(x, y, 98), .50, blur=18)
    for y, x in ((310, 650), (512, 370), (714, 590)): i.front(circle(x, y, 40))
    return i
def store():
    i = Icon('#3cc6ff', '#1a4be8', '#160c70')
    i.line('M350 420V330a162 162 0 0 1 324 0v90', ('#ffffff', '#cfe2ff'), 56, 'solid')
    i.back(circle(660, 700, 190), SUN).back(circle(330, 560, 150), ROSE)
    i.pane('M252 364H772c42 0 72 26 78 68l46 340c8 62-32 104-92 104H220c-60 0-100-42-92-104l46-340c6-42 36-68 78-68Z', .32)
    i.line('M512 480V706M404 610L512 718L620 610', W, 58)
    return i
def library():
    i = Icon('#5fe3c4', '#168a9c', '#0b2f66')
    i.pane(rect(156, 156, 712, 712, 190), .26)
    cs = [ROSE, SUN, LEAF, SKY, PLUM, ('#ffb27a', '#f0641c'), SEA, ('#ff9bdc', '#d42fa0'), ('#ffffff', '#cfdcf5')]
    for n, c in enumerate(cs): i.front(rect(226+(n % 3)*200, 226+(n//3)*200, 172, 172, 60), c)
    return i
def sign():
    i = Icon('#4fe0a0', '#0f8a72', '#06385c')
    i.back('M356 610L270 912L416 856L512 960L560 700Z', ROSE).back('M668 610L754 912L608 856L512 960L464 700Z', ('#ffb08a', '#e8432f'))
    i.back(gear(512, 440, 344, 306, 18, .6), ('#ffffff', '#c4f0dc'))
    i.pane(circle(512, 440, 236), .30, blur=20)
    i.front(circle(512, 440, 226), ('rgba(18,120,96,.80)', 'rgba(8,66,84,.88)'))
    i.line('M364 480C404 360 456 330 452 400C448 470 410 540 452 520C500 496 520 380 548 400C572 420 520 510 560 508C596 506 600 440 664 444', W, 34)
    return i
def arcade():
    i = Icon('#a77dff', '#e0409a', '#4a1090')
    i.line('M512 420V300C512 240 560 220 610 236', ('#ffffff', '#cdbcff'), 34, 'solid')
    i.back(circle(640, 236, 84), SUN)
    i.pane('M322 392H702c124 0 196 96 214 238c14 116-26 196-104 196c-62 0-96-34-132-88c-16-24-30-32-58-32H402c-28 0-42 8-58 32c-36 54-70 88-132 88c-78 0-118-80-104-196c18-142 90-238 214-238Z', .40)
    i.line('M326 480v144M254 552h144', W, 54)
    i.front(circle(694, 484, 40), ROSE).front(circle(774, 560, 40), SUN).front(circle(694, 636, 40), LEAF).front(circle(614, 560, 40), SKY)
    return i
def terminal():
    i = Icon('#2fd08c', '#0c5a63', '#071a33')
    i.back(circle(320, 330, 190), LEAF).back(circle(740, 700, 180), SEA)
    i.pane(rect(130, 196, 764, 632, 130), .14)
    i.front(rect(137, 203, 750, 618, 124), ('rgba(9,22,40,.72)', 'rgba(5,12,28,.86)'))
    for x, c in ((236, '#ff6d6d'), (302, '#ffc84a'), (368, '#4fe08a')): i.front(circle(x, 292, 22), c)
    i.line('M262 440L398 556L262 672', ('#a8ffcf', '#3be08f'), 62).line('M480 676H700', W, 58)
    return i
def code():
    i = Icon('#6f9bff', '#4a2fe0', '#1c0a66')
    i.back(rect(420, 156, 420, 420, 110), ROSE, extra='transform="rotate(10 630 366)"').back(rect(180, 480, 340, 340, 100), SUN, extra='transform="rotate(-8 350 650)"')
    i.pane(rect(156, 236, 712, 560, 130), .30)
    i.line('M388 398L262 516L388 634M636 398L762 516L636 634', W, 58).line('M556 366L468 666', ('#ffe07a', '#ffb02e'), 50)
    return i
def drop():
    i = Icon('#4fe0f0', '#1f6cf0', '#141a80')
    i.line('M184 440C366 262 658 262 840 440', ('#ffffff', '#cdeeff'), 64, 'solid').line('M300 566C420 450 604 450 724 566', ('#ffffff', '#cdeeff'), 64, 'solid')
    i.back(circle(512, 640, 150), SUN)
    i.pane(rect(296, 560, 432, 320, 110), .40, blur=24)
    i.line('M512 640V792M438 724L512 800L586 724', W, 48)
    return i
def keys():
    i = Icon('#ffd25c', '#ee7a1c', '#8a2438')
    i.back('M700 470H900V600H840V700H740V600H640Z', ('#fff3c9', '#ffcf5a'))
    i.back(circle(400, 512, 282), ('#fff3c9', '#ffb52e'))
    i.pane(circle(400, 512, 206), .30, blur=22)
    i.front('M400 372c52 0 92 40 92 92c0 36-18 64-46 80l22 104c4 22-10 36-30 36h-76c-20 0-34-14-30-36l22-104c-28-16-46-44-46-80c0-52 40-92 92-92Z')
    return i
def pulse():
    i = Icon('#ff7c8e', '#a8246f', '#330a52')
    for x, h, c in ((236, 300, SUN), (396, 460, ROSE), (556, 380, PLUM), (716, 560, SEA)): i.back(rect(x-60, 842-h, 120, h, 60), c)
    i.pane(rect(130, 300, 764, 440, 130), .34)
    i.line('M196 540H346L418 404L520 650L604 480L646 540H828', W, 50)
    return i

for f in (apps, perch, settings, credits, files, photos, camera, music, browser, notes, reminders, calendar, clock, weather, calculator, maps, translate,
          assistant, studio, journal, memos, preview, toolbox, tinker, store, library, sign, arcade, terminal, code, drop, keys, pulse):
    I[f.__name__] = f

def sheet(folder, path, dark=False):
    ids = list(I); cols, s = 7, 200
    page = Image.new('RGB', (cols*s+20, (len(ids)+cols-1)//cols*s+20), (120, 140, 170) if dark else (38, 60, 96))
    mask = Image.new('L', (720, 720), 0); ImageDraw.Draw(mask).rounded_rectangle((0, 0, 719, 719), 172, fill=255); mask = mask.resize((180, 180), Image.LANCZOS)
    for n, k in enumerate(ids):
        art = Image.open(f'{folder}/KArt-{k}.png').convert('RGB')
        if dark:
            a, b = ([int(v*.24) for v in art.getpixel(p)] for p in ((SIZE//2, 6), (SIZE//2, SIZE-7)))
            g = Image.new('RGB', (1, 2)); g.putpixel((0, 0), tuple(a)); g.putpixel((0, 1), tuple(b)); art = g.resize((SIZE, SIZE), Image.BILINEAR).convert('RGBA')
            art.alpha_composite(Image.open(f'{folder}/KArt-{k}-fg.png').convert('RGBA')); art = art.convert('RGB')
        page.paste(art.resize((180, 180), Image.LANCZOS), (20+n % cols*s, 20+n//cols*s), mask)
    page.save(path)

def shot(svg): return Image.open(io.BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=svg)))).convert('RGBA')
def save(job):
    k, out = job
    shot(I[k]().svg(True)).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS).save(f'{out}/KArt-{k}.png', optimize=True)
    shot(I[k]().svg(False)).resize((SIZE, SIZE), Image.LANCZOS).save(f'{out}/KArt-{k}-fg.png', optimize=True)

if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor() as pool: list(pool.map(save, [(k, out) for k in I]))
    sheet(out, '/tmp/sheet.png'); sheet(out, '/tmp/dark.png', True)
