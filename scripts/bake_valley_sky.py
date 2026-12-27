"""Integrate a cumulus layer into four linear coefficients per sky direction.

Requires PyTorch and Pillow only while baking. Coordinates in kilometres. Store
opacity and premultiplied illumination from the east, overhead and west so the
game can follow the sun with one texture lookup.
"""

import math
from pathlib import Path

import torch
from PIL import Image
from torch.nn import functional as F

DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")
OUTPUT = Path(__file__).resolve().parents[1] / "godot/map/valley_sky.png"
WIDTH, HEIGHT = 2048, 512
DEPTH, SIDE = 88, 640
BASE, TOP, SPAN = 1.25, 3.15, 32.0
STEP = (TOP - BASE) / DEPTH


def noise(cells, layers):
    values = torch.randn((1, 1, layers, cells, cells), device=DEVICE)
    return F.interpolate(values, (DEPTH, SIDE, SIDE), mode="trilinear", align_corners=False)[0, 0]


def volume():
    torch.manual_seed(20710403)
    h = (torch.arange(DEPTH, device=DEVICE)[:, None, None] + .5) / DEPTH
    body = .95 * noise(12, 2) + .58 * noise(24, 3) + .33 * noise(47, 5)
    erosion = .22 * noise(102, 8) + .14 * noise(216, 17) + .08 * noise(459, 34)
    # A fairly flat condensation base below billowing tops.
    density = body + erosion - .13 - 1.87 * h**2 - 1.2 * torch.exp(-h * 17)
    return (density * 1.6).clamp(0, 1) * (h * 11).clamp(0, 1) * ((1 - h) * 9).clamp(0, 1)


def integrate(density):
    azimuth = (torch.arange(WIDTH, device=DEVICE) + .5) * (math.tau / WIDTH)
    altitude = (torch.arange(HEIGHT, device=DEVICE)[:, None] + .5) * (math.pi / 2 / HEIGHT)
    elevation = altitude.cos().clamp_min(.001)
    slope = torch.stack((azimuth.sin(), -azimuth.cos()), dim=-1) * altitude.tan()[:, :, None]
    extinction = STEP * 5.6 / elevation
    light_depth = torch.zeros((3, SIDE, SIDE), device=DEVICE)
    sky = torch.zeros((4, HEIGHT, WIDTH), device=DEVICE)
    # The angled rays advance one voxel per slice, about 23 degrees above the horizon.
    scale = torch.tensor([math.hypot(STEP, SPAN / SIDE), STEP,
                          math.hypot(STEP, SPAN / SIDE)], device=DEVICE)[:, None, None]
    for i in reversed(range(DEPTH)):
        cloud = density[i]
        light_depth[0] = light_depth[0].roll(-1, 1)
        light_depth[2] = light_depth[2].roll(1, 1)
        illumination = torch.exp(-2.45 * light_depth)
        light_depth += cloud * scale
        layer = torch.cat((cloud[None], illumination))
        grid = slope * ((BASE + (i + .5) * STEP) * 2 / SPAN)
        view = F.grid_sample(layer[None], grid[None], align_corners=False)[0]
        edge = (1 - grid.abs().amax(2)).clamp(0, .33) / .33
        alpha = 1 - torch.exp(-view[0] * extinction * edge)
        # Back-to-front compositing integrates opacity and attenuates distant light.
        sky *= 1 - alpha
        sky[0] += alpha
        sky[1:] += view[1:] * alpha
    return sky


if __name__ == "__main__":
    print(torch.__version__, torch.cuda.get_device_name() if DEVICE.type == "cuda" else "CPU")
    sky = integrate(volume())
    assert torch.isfinite(sky).all() and (sky[1:] <= sky[0] + 1e-5).all()
    print("Average coverage by elevation", [round(x.mean().item(), 3) for x in sky[0].chunk(8)])
    print("Light ranges", [round(x.std().item(), 3) for x in sky[1:]])
    pixels = (sky.permute(1, 2, 0).clamp(0, 1) * 255).round().byte().cpu().numpy()
    Image.fromarray(pixels).save(OUTPUT)
