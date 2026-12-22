"""Optional driver-entry phase study. No SPU registers or PCM are sampled."""

from shop_route import buttons, verify_stop


def profile(path, first, stop, work):
    entries = {}
    for line in path.read_text().splitlines():
        if line.startswith("J "):
            n, cycle = map(int, line.split()[1:])
            if first <= n < stop:
                if n in entries:
                    raise ValueError(f"Duplicate driver entry at {n}")
                entries[n] = cycle
    # Anchor to the first modeled even-sample service boundary.
    origin = (entries[first] + work) // 1536 * 1536
    return "".join(f"{entries[n] - origin - (n-first)*263*2146}\n" for n in range(first, stop))


def capture(k, destination, replay):
    destination.mkdir(mode=0o700)
    replay(k, "street", "v4", 1, 536, {59: 8, 71: 0, 179: 32784}, "kendo", "street-room")
    replay(k, "city-phase", None, None, 865, {0: 32784}, "kendo", "driver-profile",
           checkpoint=k / "kendo-street/room.pb")
    street = profile(k / "kendo-city-phase/frames", 3, 865, 16128)
    replay(k, "shop-phase", "v28", 1200, 7920, buttons, "kendo", "driver-profile")
    shop = k / "kendo-shop-phase/frames"
    verify_stop(shop, False, 7920)
    (destination / "shop.txt").write_text(profile(shop, 480, 7920, 9521))
    (destination / "street.txt").write_text(street)
