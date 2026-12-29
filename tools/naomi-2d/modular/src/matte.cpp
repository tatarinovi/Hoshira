#include <QImage>
#include <array>
#include <algorithm>
#include <cmath>
#include <cstdio>

// Matte for view 0°. Keep the original grid and undo the pale blue
// contribution at silhouette pixels before filtering any triangles.
int main(int argc, char **argv) {
    if (argc != 3)
        return 1;
    QImage sheet(argv[1]);
    if (sheet.size() != QSize(2610, 1152))
        return 2;
    auto a = sheet.copy(0, 0, 640, 1080).convertToFormat(QImage::Format_RGB32);
    QImage out(a.size(), QImage::Format_ARGB32);
    out.fill(0);
    auto empty = [](QRgb c) {
        int r = qRed(c), g = qGreen(c), b = qBlue(c);
        return r > 207 && g > 213 && b > 226 && b >= r + 3 && g >= r - 2;
    };
    for (int y = 1; y < a.height() - 1; y++)
        for (int x = 1; x < a.width() - 1; x++) {
            auto c = a.pixel(x, y);
            if (empty(c))
                continue;
            bool edge = false;
            for (int j = -1; j <= 1; j++)
                for (int i = -1; i <= 1; i++)
                    edge |= empty(a.pixel(x + i, y + j));
            int r = qRed(c), g = qGreen(c), b = qBlue(c);
            // Anti-aliased fingertips enclose tiny wedges of nearly white matte.
            if (y > 502 && y < 572 && (x < 117 || x > 518) && r - b < 19 && g > 129) {
                double coverage = std::clamp((233. - g) / 174., 0., 1.);
                if (coverage > .055)
                    out.setPixel(x, y, qRgba(96, 59, 58, qRound(255 * coverage)));
                continue;
            }
            // The narrow gaps between locks contain resampled background even
            // where no pixel is entirely clear. Estimate coverage from the ink.
            const bool locks =
                y > 101 && y < 219 && (x < 270 || x > 386 || (y > 164 && (x < 300 || x > 339)));
            if (locks && b > g && (g > 132 || (edge && g > 93))) {
                double cover = std::clamp((226. - g) / 177, 0., 1.);
                if (cover > .04)
                    out.setPixel(x, y, qRgba(74, 49, 78, qRound(255 * cover)));
                continue;
            }
            if (!edge || (y > 112 && y < 165 && x > 266 && x < 373)) {
                out.setPixel(x, y, c);
                continue;
            }
            if (r > 218 && g > 220 && b > 235)
                continue;
            const bool hair = y < 221 && !(y > 180 && x > 293 && x < 347);
            double v =
                std::max({(224 - r) / (hair ? 183. : 146.), (230 - g) / (hair ? 205. : 183.),
                          (244 - b) / (hair ? 190. : 192.), (r - b + 20) / 62., (r - 224) / 31., .0});
            v = std::min(1., v);
            if (v < 0.09)
                continue;
            auto unmix = [v](int f, int bg) { return std::clamp(qRound((f - bg) / v + bg), 0, 255); };
            out.setPixel(x, y, qRgba(unmix(r, 224), unmix(g, 230), unmix(b, 244), qRound(v * 255)));
        }
    return out.save(argv[2]) ? 0 : 3;
}
