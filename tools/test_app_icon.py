"""Unit tests for tools/app_icon.py.

    python3 -m unittest discover -s tools -p 'test_*.py'
"""
import os
import tempfile
import unittest

import app_icon

RESOURCES = os.path.join(os.path.dirname(__file__), "..", "Schiesstagebuch", "Resources")


class AppIconBackgroundTests(unittest.TestCase):
    def test_every_appearance(self):
        self.assertEqual(set(app_icon.PALETTES), {"", "-Dark", "-Tinted"})

    def test_light_is_beige_dark_is_navy_tinted_is_black(self):
        expected = {"": app_icon.BEIGE, "-Dark": app_icon.NAVY, "-Tinted": app_icon.BLACK}
        for suffix, bg in expected.items():
            p = app_icon.PALETTES[suffix]
            self.assertEqual(p["bg_open"], bg, suffix)
            self.assertEqual(p["bg_hard"], bg, suffix)

    def test_svg_uses_the_background(self):
        for draw in (app_icon.open_journal, app_icon.hardcover):
            for p in app_icon.PALETTES.values():
                svg = draw(p)
                self.assertTrue(svg.startswith("<svg") and svg.endswith("</svg>"))
                top, bottom = p["bg_open"] if draw is app_icon.open_journal else p["bg_hard"]
                self.assertIn(f'stop-color="{top}"', svg)
                self.assertIn(f'stop-color="{bottom}"', svg)


class IconComposerTests(unittest.TestCase):
    LAYERS = (app_icon.open_journal_layers, app_icon.hardcover_layers)

    def test_layer_names(self):
        for layers in self.LAYERS:
            names = [n for n, _ in layers(app_icon.PALETTES[""])]
            self.assertEqual(names, sorted(set(names)))  # unique, numbered back to front
            self.assertTrue(all(n[0].isdigit() and n[1] == "-" for n in names), names)

    def test_layers_make_up_the_flat_icon(self):
        # Same artwork in the same order as the flat icon, only without the background.
        p = app_icon.PALETTES[""]
        for layers, flat in zip(self.LAYERS, (app_icon.open_journal, app_icon.hardcover)):
            body = "".join(b for _, b in layers(p))
            self.assertIn(body, flat(p))

    def test_icon_json(self):
        for layers in self.LAYERS:
            doc = app_icon.icon_json(layers(app_icon.PALETTES[""]))
            self.assertLessEqual(len(doc["groups"]), 4)  # Icon Composer's limit
            names = [layer["image-name"] for g in doc["groups"] for layer in g["layers"]]
            self.assertEqual(names[0], "3-target.svg")  # groups run front to back
            fills = {f.get("appearance", "light"): f["value"]["automatic-gradient"] for f in doc["fill-specializations"]}
            self.assertEqual(fills, {"light": app_icon._colour(app_icon.BEIGE[0]),
                                     "dark": app_icon._colour(app_icon.NAVY[0])})

    def test_colour(self):
        self.assertEqual(app_icon._colour("#FF0080"), "srgb:1.00000,0.00000,0.50196,1.00000")

    def test_bundles_in_the_app_are_up_to_date(self):
        with tempfile.TemporaryDirectory() as tmp:
            app_icon.write_icon(tmp, "AppIcon", app_icon.open_journal_layers(app_icon.PALETTES[""]))
            app_icon.write_icon(tmp, "AppIconHardcover", app_icon.hardcover_layers(app_icon.PALETTES[""]))
            for name in ("AppIcon.icon", "AppIconHardcover.icon"):
                fresh = sorted(os.listdir(os.path.join(tmp, name, "Assets")))
                self.assertEqual(sorted(os.listdir(os.path.join(RESOURCES, name, "Assets"))), fresh, name)
                for rel in ["icon.json"] + [os.path.join("Assets", f) for f in fresh]:
                    with open(os.path.join(tmp, name, rel)) as a, open(os.path.join(RESOURCES, name, rel)) as b:
                        self.assertEqual(b.read(), a.read(), f"{name}/{rel}: run tools/app_icon.py --icon Schiesstagebuch/Resources")


if __name__ == "__main__":
    unittest.main()
