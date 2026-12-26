"""Illustrative Kathmandu Valley public vehicles, facing Godot -Z in metres."""

from vehicles import (
    AMBER, BLACK, CHROME, GLASS, GOLD, HEADLIGHT, IVORY, STEEL, TAILLIGHT,
    box, export, hull, ring, rod, wheel,
)

GREEN = "218552"
DARK = "134338"


def route_board(y, front, scale, number):
    """Paint a contrasting two-digit route board behind the windscreen."""
    yield box((0, y, front), (scale * 3.6, scale * 1.5, .04), BLACK)
    strokes = [(0, .55, .59, .1), (.29, .28, .10, .53), (.29, -.28, .10, .53),
               (0, -.55, .59, .1), (-.29, -.28, .10, .53), (-.29, .28, .10, .53), (0, 0, .59, .1)]
    for i, digit in enumerate(number):
        pos = (.5 - i) * 1.02
        for index in {"0": "012345", "1": "12", "3": "01236"}[digit]:
            x, dy, w, h = strokes[int(index)]
            yield box(((pos - x) * scale, y + dy * scale, front - .024), (w * scale, h * scale, .01), GOLD)


def bus():
    w, length = 1.12, 4.16
    yield hull([ring(.36, 1.03, -4.08, 4.08), ring(.62, w, -length, length),
                ring(1.42, w, -length, length)], GREEN)
    yield hull([ring(1.42, 1.105, -4.15, 4.15), ring(2.61, 1.09, -4., 4.1)], GLASS)
    yield hull([ring(2.61, w, -4.05, 4.13), ring(2.83, 1.09, -4.01, 4.1),
                ring(2.97, .88, -3.85, 3.98)], GREEN)
    for z in (-2., .3, 2.6):
        yield box((0, 2.99, z), (1.25, .10, .9), IVORY)
    for s in (-1, 1):
        # Upper row of sliding panes and interrupted cream belt stripe.
        for y, h, color in [(1.04, .055, GOLD), (1.24, .18, IVORY), (1.46, .055, BLACK),
                            (2.27, .045, STEEL), (2.65, .055, IVORY)]:
            yield box((s * 1.11, y, 0), (.04, h, 8.), color)
        for z in [-3.97, -3., -2., -1., 0., 1., 2., 3., 4.]:
            yield box((s * 1.1, 2., z), (.08, 1.22, .085), BLACK if abs(z) < 3.5 else GREEN)
        for z in [-2.54, 2.54]:
            yield from wheel(s * 1., z, .455)
            yield box((s * 1.108, .965, z), (.055, .078, 1.15), DARK)
        for z in [-3.6, -1.35, 1.3, 3.57]:
            yield box((s * 1.119, .59, z), (.05, .087, .158), AMBER)
        yield rod((s * 1., 2.55, -3.9), (s * 1.32, 2.5, -4.03), .029, BLACK)
        yield box((s * 1.32, 2.27, -4.04), (.179, .42, .126), BLACK)
        yield box((s * 1.32, 2.27, -3.97), (.14, .38, .02), CHROME)
        yield box((0, .51, s * 4.14), (2.17, .18, .14), DARK)
        yield box((0, .59, s * 4.22), (.46, .14, .03), BLACK)
        for end, lamp in [(-1, HEADLIGHT), (1, TAILLIGHT)]:
            yield box((s * .832, .83, end * 4.157), (.41, .22, .073), BLACK)
            yield box((s * .807, .83, end * 4.19), (.305, .155, .025), lamp)
            yield box((s * .988, .83, end * 4.19), (.054, .155, .025), AMBER)
            yield box((s * .81, 2.73, end * 4.107), (.139, .074, .07), AMBER)
        yield rod((s * .87, 1.44, -4.17), (s * .62, 2.03, -4.09), .016, BLACK)
        yield rod((s * .73, 1.79, -4.14), (s * .45, 2.29, -4.09), .016, BLACK)
    # Kerb-side folding doors, entry steps and vertical grab rails.
    for z in (-3.49, 3.5):
        yield box((-1.139, 1.49, z), (.065, 2.21, .93), BLACK)
        for side in (-1, 1):
            for y in (1.02, 2.):
                yield box((-1.177, y, z + side * .215), (.02, .848, .35), GLASS)
            yield box((-1.198, 1.44, z + side * .365), (.025, 1.42, .022), GOLD)
        yield box((-1.135, .32, z), (.148, .073, .95), STEEL)
    yield box((0, .89, -4.16), (1.1, .38, .06), DARK)
    for i in range(4):
        yield box((0, .76 + i * .084, -4.2), (1.05, .022, .02), CHROME)
    yield box((0, 1.98, -4.127), (.05, 1.19, .067), BLACK)
    yield from route_board(2.406, -4.156, .226, "01")


def tempo():
    # Narrow three-wheeled cab, white passenger shell and rear entrance.
    yield hull([ring(.32, .64, -.78, 1.46), ring(.72, .69, -1.38, 1.48),
                ring(.99, .695, -1.43, 1.48)], IVORY)
    yield hull([ring(.99, .67, -1.43, 1.45), ring(1.77, .66, -1.22, 1.45)], GLASS)
    yield hull([ring(1.76, .73, -1.33, 1.49), ring(1.9, .7, -1.3, 1.46),
                ring(1.99, .56, -1.2, 1.38)], IVORY)
    yield from wheel(0., -.995, .274)
    yield box((0, .595, -1.02), (.41, .132, .64), GREEN)
    for s in (-1, 1):
        yield from wheel(s * .564, .91, .273)
        yield rod((s * .093, .28, -.995), (s * .093, .81, -.89), .032, STEEL)
        for z in (-1.19, -.48, .14, .78, 1.37):
            yield box((s * .662, 1.37, z), (.062, .839, .073), IVORY)
        for y in (1.14, 1.55):
            yield box((s * .68, y, .45), (.029, .039, 1.83), STEEL)
        for y, h, color in [(.739, .139, GREEN), (.865, .038, GREEN), (1.815, .055, GREEN)]:
            yield box((s * .701, y, .1), (.023, h, 2.53), color)
        yield rod((s * .59, 1.09, -1.34), (s * .84, 1.34, -1.27), .018, BLACK)
        yield box((s * .84, 1.37, -1.269), (.11, .18, .043), BLACK)
        yield box((s * .45, .84, -1.434), (.21, .126, .031), HEADLIGHT)
        yield box((s * .583, .845, -1.42), (.06, .116, .032), AMBER)
        yield box((s * .548, .69, 1.485), (.146, .218, .045), TAILLIGHT)
        yield rod((s * .405, .4, 1.53), (s * .405, 1.75, 1.53), .025, CHROME)
    yield rod((0., .99, -1.434), (0., 1.74, -1.24), .022, IVORY)
    yield box((0, .69, -1.409), (.37, .11, .05), BLACK)
    yield box((0, .57, -1.539), (1.04, .078, .103), BLACK)
    yield box((0, 1.08, 1.491), (.73, 1.37, .044), DARK)
    yield box((0, .303, 1.482), (.91, .09, .217), STEEL)
    yield from route_board(1.65, -1.375, .13, "03")


if __name__ == "__main__":
    export("city_bus", bus())
    export("safa_tempo", tempo())
