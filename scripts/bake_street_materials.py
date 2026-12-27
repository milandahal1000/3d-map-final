"""Bake periodic linear shader data with PyTorch (CUDA or CPU) and Pillow."""

from pathlib import Path

import torch
from PIL import Image
from torch.nn import functional as F

OUTPUT = Path(__file__).resolve().parents[1] / "godot/map"
DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
SIZE = 3072  # Nine samples per output texel.


def noise(width, height=None):
    # Periodic bicubic interpolation with a two-sample gutter on every side.
    height = height or width
    tile = torch.randn((1, 1, height, width), device=DEVICE)
    tile = F.pad(tile, (2, 2, 2, 2), mode="circular")
    coord = (torch.arange(SIZE, device=DEVICE) + .5) / SIZE * 2 - 1
    x = coord * (width / (width + 4))
    y = coord * (height / (height + 4))
    grid = torch.stack(torch.meshgrid(x, y, indexing="xy"), dim=-1)
    return F.grid_sample(tile, grid[None], mode="bicubic", align_corners=False)[0, 0]


def ramp(x, start, end):
    v = ((x - start) / (end - start)).clamp(0, 1)
    return v * v * (3 - 2 * v)


def save(name, height, tone, mask):
    # Height in output texels. Negative central differences point away from a ridge.
    data = F.avg_pool2d(torch.stack((height, tone, mask)), 3)
    h, tone, mask = data
    dx, dy = [.5 * (h.roll(1, axis) - h.roll(-1, axis)) for axis in (1, 0)]
    channels = torch.stack((.5 + dx, .5 + dy, tone, mask), dim=-1)
    assert torch.isfinite(channels).all() and (channels.std((0, 1)) > .012).all()
    print(name, "channel deviations", [round(v, 3) for v in channels.std((0, 1)).tolist()])
    pixels = (channels.clamp(0, 1) * 255).round().byte().cpu().numpy()
    Image.fromarray(pixels).save(OUTPUT / (name + ".png"))


def asphalt():
    # Eight metres. Slumped repairs, meandering fissures, embedded gravel and pits.
    torch.manual_seed(20710401)
    dust = .56 * noise(9) + .28 * noise(44) + .16 * noise(133)
    chips = noise(830)
    sand = torch.randn_like(chips)
    gravel = ramp(chips, .65, 1.72)
    tar = noise(4) + .18 * noise(15) + .07 * noise(49) + .02 * noise(141)
    patch = ramp(tar, .71, .76)
    seam = 1 - ramp((tar - .73).abs(), .009, .047)
    fault = noise(6) + .22 * noise(24) + .10 * noise(72) + .043 * noise(220)
    cracks = (1 - ramp(fault.abs(), .014, .058)) * ramp(dust, -.42, .51)
    crack = torch.maximum(seam, cracks)
    grit = chips * .62 + sand * .45 + gravel * .60
    height = .137 * grit + .31 * dust - .44 * crack + .34 * patch
    tone = .49 + .085 * dust + .134 * grit - .35 * crack - .083 * patch
    # Low areas collect rainwater. Keep this channel free of the high-frequency grain.
    retention = .50 - .14 * dust - .11 * patch + .16 * noise(5) + .22 * crack
    save("asphalt", height, tone, retention)


def masonry():
    # 3.2 metres. Staggered courses of fired clay and an independent plaster channel.
    torch.manual_seed(20710402)
    coord = (torch.arange(SIZE, device=DEVICE) + .5) / SIZE
    chips = noise(389)
    firing = noise(27, 51)
    grain = .65 * noise(892) + .35 * torch.randn_like(chips)
    v = coord[:, None] * 40 + .035 * noise(8, 34) + .019 * chips
    row = v.floor().long() % 40
    u = coord * 12 + row * .5 + .017 * noise(38) + .009 * grain
    kiln = torch.randn((40, 12), device=DEVICE)[row, u.floor().long() % 12]
    edge = torch.minimum((.5 - (u.frac().abs() - .5).abs()) * 85.33,
                         (.5 - (v.frac().abs() - .5).abs()) * 25.6)
    face = ramp(edge - .88 * (chips - .67).relu(), .48, 3.55)
    rough = .53 * chips + .52 * grain + .24 * firing
    height = face * (.96 + .097 * kiln) + .14 * rough
    tone = .26 + face * (.264 + .09 * kiln) + .07 * rough + .039 * firing
    stains = noise(38, 5) + .59 * noise(145, 8)
    plaster = .51 + .108 * rough + .095 * noise(7) - .136 * (stains - .65).relu()
    save("masonry", height, tone, plaster)


if __name__ == "__main__":
    print(torch.__version__, torch.cuda.get_device_name() if DEVICE.type == "cuda" else "CPU")
    asphalt()
    masonry()
