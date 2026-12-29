// Проверяем упакованные узлы той же замкнутой кривой, что в turn.vert.
// Положительная ширина ячейки на каждой широте и монотонная высота
// гарантируют правильный порядок вершин обоих треугольников.
#include <QImage>
#include <algorithm>
#include <array>
#include <cmath>
#include <iostream>

namespace {
using Curve = std::array<double, 8>;

bool positive(const Curve &gap) {
    for (int k = 0; k < 8; ++k) {
        const double a = gap[(k + 7) % 8], b = gap[k], c = gap[(k + 1) % 8], d = gap[(k + 2) % 8];
        // Минимум кубического полинома находится на концах отрезка
        // либо в одном из двух корней его производной.
        double u = .5 * (c - a), v = a - 2.5 * b + 2 * c - .5 * d, w = .5 * (d - a + 3 * (b - c));
        auto value = [&](double t) { return b + t * (u + t * (v + t * w)); };
        if (b <= 0) return false;
        if (w == 0) {
            if (v > 0 && value(std::clamp(-u / (2 * v), 0., 1.)) <= 0) return false;
        } else if (double disc = v * v - 3 * w * u; disc >= 0) {
            double minimum = (-v + std::sqrt(disc)) / (3 * w);
            if (minimum > 0 && minimum < 1 && value(minimum) <= 0) return false;
        }
    }
    return true;
}

bool verify(const QImage &im) {
    if (im.width() != 2048 || (im.height() != 1400 && im.height() != 2432)) return false;
    for (int y = 0; y < im.height(); ++y) {
        if (!qAlpha(im.pixel(0, y))) {
            if (y < 1384 || im.height() != 1400) return false;
            continue;
        }
        std::array<Curve, 13> gaps{};
        // No bright fur may remain on the crown underneath the ears.
        // Skip the mesh data in the first 24 columns of each sector.
        if (im.height() == 1400 && y >= 40 && y < 81)
            for (int x = 0; x < im.width(); ++x) {
                if (x % 256 < 24) continue;
                auto c = im.pixel(x, y);
                if (qAlpha(c) > 200 && qGreen(c) > 155) {
                    std::cerr << "Мех в слое волос, x=" << x << ", y=" << y << '\n';
                    return false;
                }
            }
        for (int k = 0; k < 8; ++k) {
            const int x = k * 256;
            auto knot = [&](int i) {
                auto p = im.pixel(x + i, y);
                return qRed(p) * 256 + qGreen(p);
            };
            for (int i = 1; i <= 12; ++i) gaps[i][k] = knot(i) - knot(i - 1);
            // Фазы век — независимые текстурные полосы, без рёбер между ними.
            const bool lid = im.height() == 1400 && y >= 1040 && y <= 1280;
            gaps[0][k] = lid ? 4 : 4 + qBlue(im.pixel(x, y)) - qBlue(im.pixel(x, std::max(y - 1, 0)));
        }
        for (const auto &gap : gaps)
            if (!positive(gap)) {
                std::cerr << "Сетка вывернулась, строка " << y << '\n';
                return false;
            }
    }
    return true;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 6) return 2;
    for (int i = 1; i < argc; ++i)
        if (!verify(QImage(argv[i]))) {
            std::cerr << argv[i] << '\n';
            return 1;
        }
    std::cout << "NAOMI_ROTATION_MESH_PASS\n";
}
