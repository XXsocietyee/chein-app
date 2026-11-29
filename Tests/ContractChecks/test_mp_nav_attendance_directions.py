"""mp-nav r3: attendance 集合点 → 导航 (MP event-attendance index.js:16 gcj02, :156-160 navigate → wx.openLocation scale 16).

The attendance meeting point is stored as WGS-84; the MP converts it to GCJ-02 before opening the map. The app handed the
raw WGS-84 point to Apple Maps, so the pin landed a few hundred metres off in China. Mirrors the MP formula and checks the
view uses the Core helper."""
import math
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
CORE = (W / 'Core/OfficialAttendanceService.swift').read_text()
PROJ = (W / 'Core/RuntimeLocationProjection.swift').read_text()
VIEW = (W / 'App/PlayAreaPopupCloseSurfaces.swift').read_text()


def mp_gcj02(lat, lng):
    a, ee, pi = 6378245.0, 0.00669342162296594323, math.pi
    if lng < 72.004 or lng > 137.8347 or lat < 0.8293 or lat > 55.8271:
        return lat, lng
    x, y = lng - 105.0, lat - 35.0
    dlat = -100.0 + 2.0*x + 3.0*y + 0.2*y*y + 0.1*x*y + 0.2*math.sqrt(abs(x)) + (20.0*math.sin(6.0*x*pi) + 20.0*math.sin(2.0*x*pi))*2.0/3.0 + (20.0*math.sin(y*pi) + 40.0*math.sin(y/3.0*pi))*2.0/3.0 + (160.0*math.sin(y/12.0*pi) + 320*math.sin(y*pi/30.0))*2.0/3.0
    dlng = 300.0 + x + 2.0*y + 0.1*x*x + 0.1*x*y + 0.1*math.sqrt(abs(x)) + (20.0*math.sin(6.0*x*pi) + 20.0*math.sin(2.0*x*pi))*2.0/3.0 + (20.0*math.sin(x*pi) + 40.0*math.sin(x/3.0*pi))*2.0/3.0 + (150.0*math.sin(x/12.0*pi) + 300.0*math.sin(x/30.0*pi))*2.0/3.0
    rad = lat/180.0*pi
    magic = 1 - ee*math.sin(rad)**2
    sq = math.sqrt(magic)
    return lat + dlat*180.0/((a*(1-ee))/(magic*sq)*pi), lng + dlng*180.0/(a/sq*math.cos(rad)*pi)


class AttendanceDirectionsTests(unittest.TestCase):
    def test_core_converts_once_with_the_shared_projection(self):
        self.assertIn('public enum OfficialAttendanceDirections', CORE)
        self.assertIn('RuntimeLocationProjection.MapCenter(coordinate: raw, datum: .wgs84)', CORE)
        self.assertIn('RuntimeLocationProjection.gcj02MapCenter(center)', CORE)
        self.assertIn('URLQueryItem(name: "z", value: "16")', CORE)
        # the shared projection has the MP's China bounding box
        self.assertIn('lng >= 72.004, lng <= 137.8347, lat >= 0.8293, lat <= 55.8271', PROJ)

    def test_view_uses_the_helper_not_raw_coordinates(self):
        self.assertIn('let url = OfficialAttendanceDirections.mapsURL(snapshot)', VIEW)
        self.assertNotIn('value: "\\(lat),\\(lng)"', VIEW)

    def test_expected_values_in_core_test_match_the_mp_formula(self):
        lat, lng = mp_gcj02(30.2590, 120.1300)
        self.assertAlmostEqual(lat, 30.256708299537063, places=9)
        self.assertAlmostEqual(lng, 120.13475875574993, places=9)
        self.assertEqual(mp_gcj02(37.8087, -122.4098), (37.8087, -122.4098))


if __name__ == '__main__':
    unittest.main()
