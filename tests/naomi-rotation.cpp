// Проверяем упакованные узлы той же замкнутой кривой, что в turn.vert.
// Положительная ширина ячейки на каждой широте и монотонная высота
// гарантируют правильный порядок вершин обоих треугольников.
#include <QImage>
#include <algorithm>
#include <array>
#include <cmath>
#include <iostream>

namespace {
using Curve = std::array<double, 16>;

bool positive(const Curve &gap, int n) {
    for (int k = 0; k < n; ++k) {
        const double a = gap[(k + n - 1) % n], b = gap[k], c = gap[(k + 1) % n], d = gap[(k + 2) % n];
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

// Между коленом и бедром у каждой отдельной ноги один сплошной
// срез. Линия соседней ноги не должна появляться внутри него.
bool thigh(const QImage &im, int x, int y) {
    int first = 24, last = 247;
    auto skin = [&](int col) { return qAlpha(im.pixel(x + col, y)) >= 160; };
    while (first <= last && !skin(first)) ++first;
    while (first <= last && !skin(last)) --last;
    if (first >= last) return false;
    for (int col = first; col <= last; ++col) {
        if (!skin(col)) return false;
        if (col > first + 8 && col < last - 8 && qGreen(im.pixel(x + col, y)) < 130)
            return false;
    }
    return true;
}

// Ширина от пятки до пальцев в координатах рига. Проверяем
// обе ноги в каждом ракурсе 3/4, включая зеркальные проекции.
bool feet(const QImage &im) {
    for (int k : {1, 3, 5, 7}) {
        for (int start : {1376, 1904}) {
            double left = 420, right = 0;
            for (int y = 982; y < 1033; ++y) {
                auto row = start + y - 524;
                auto knot = [&](int i) {
                    auto c = im.pixel(k * 256 + i, row);
                    return (256 * qRed(c) + qGreen(c)) / 128.;
                };
                for (int x = 0; x < 224; ++x) {
                    if (qAlpha(im.pixel(k * 256 + 24 + x, row)) < 160) continue;
                    double u = (x + .5) * 12 / 224;
                    auto at = std::lerp(knot(int(u)), knot(int(u) + 1), u - int(u));
                    left = std::min(left, at);
                    right = std::max(right, at);
                }
            }
            double width = right - left;
            if (std::abs(width - (k == 1 || k == 7 ? 87 : 110)) > 4) {
                std::cerr << "Контур стопы, сектор " << k << ", слой " << start << ", ширина " << width << '\n';
                return false;
            }
        }
    }
    return true;
}

bool verify(const QImage &im, int asset) {
    const bool base = asset == 2, cargo = asset == 3 || asset == 4;
    const int height = asset == 1 ? 1400 : 2432;
    if (im.width() != 2048 || im.height() != height + (base ? 512 : asset == 1 ? 224 : 0)) return false;
    if (base && !feet(im)) return false;
    for (int y = 0; y < height; ++y) {
        if (!qAlpha(im.pixel(0, y))) {
            if (y < 1384 || asset != 1) return false;
            continue;
        }
        std::array<Curve, 13> gaps{};
        // No bright fur may remain on the crown underneath the ears.
        // Skip the mesh data in the first 24 columns of each sector.
        if (asset == 1 && y >= 40 && y < 81)
            for (int x = 0; x < im.width(); ++x) {
                if (x % 256 < 24) continue;
                auto c = im.pixel(x, y);
                if (qAlpha(c) > 200 && qGreen(c) > 155) {
                    std::cerr << "Мех в слое волос, x=" << x << ", y=" << y << '\n';
                    return false;
                }
            }
        // Корпус базы чередует основные и промежуточные ракурсы.
        // Проверяем реальные соседства, в том числе переход 337,5° → 0°.
        const bool torso = base && y < 512;
        const int n = torso ? 16 : 8;
        for (int k = 0; k < n; ++k) {
            const int x = (torso ? k / 2 : k) * 256;
            const int row = y + (torso && k % 2 ? 2432 : 0);
            if (asset == 1 && y < 224)
                for (int col = 24; col < 248; ++col) {
                    auto motion = im.pixel(x + col, 1400 + y);
                    if (qAlpha(motion) != 255 || std::abs(qRed(motion) - 128) > 5 * 16) return false;
                }
            if (base && k % 2 && y >= 1376) {
                int legY = 524 + (y - 1376) % 528;
                if (legY >= 580 && legY <= 742 && !thigh(im, x, row)) {
                    std::cerr << "Второй контур бедра, строка " << legY << ", сектор " << k << '\n';
                    return false;
                }
            }
            if (torso && y >= 248 - 156 && y < 375 - 156) {
                auto a = im.pixel(x + 13, row), b = im.pixel(x + 14, row);
                if (!(0 < qRed(a) && qRed(a) < qGreen(a) && qGreen(a) < qRed(b) &&
                      qRed(b) < qGreen(b) && qGreen(b) < 224)) return false;
            }
            if (torso && y == 448)
                for (int i = 24; i < 248; ++i) {
                    auto band = im.pixel(x + i, row);
                    if (qRed(band) <= 0 || qGreen(band) <= qRed(band) || qGreen(band) >= 156)
                        return false;
                }
            auto knot = [&](int i) {
                auto p = im.pixel(x + i, row);
                if (qAlpha(p) != 255) return -1;
                return qRed(p) * 256 + qGreen(p);
            };
            if (knot(0) < 0) return false;
            for (int i = 1; i <= 12; ++i) gaps[i][k] = knot(i) - knot(i - 1);
            // Подбородок и концы прядей не должны вытягивать соседние
            // широты. В карте координат один пиксель равен 128 единицам.
            if (asset == 1 && y >= 40 && y <= 210)
                for (int i = 0; i <= 12; ++i) {
                    auto prev = im.pixel(x + i, y - 1);
                    if (std::abs(knot(i) - qRed(prev) * 256 - qGreen(prev)) > 4 * 128) {
                        std::cerr << "Сдвиг пряди, строка " << y << ", сектор " << k << '\n';
                        return false;
                    }
                }
            // У обоих карманов область между швами и каждый внешний
            // отступ имеют положительную ширину даже на границе секторов.
            if (cargo && y >= 447 - 156 && y < 598 - 156)
                for (int i : {13, 14}) {
                    auto uv = im.pixel(x + i, y);
                    if (qRed(uv) == 0 || qGreen(uv) >= 255 || qRed(uv) >= qGreen(uv) ||
                        (y >= 500 - 156 && y <= 555 - 156 && qBlue(uv) != 255)) {
                        std::cerr << "Швы кармана, строка " << y << ", сектор " << k << '\n';
                        return false;
                    }
                }
            // Фазы век — независимые текстурные полосы, без рёбер между ними.
            const bool lid = asset == 1 && y >= 1040 && y <= 1280;
            gaps[0][k] = lid ? 4 : 4 + qBlue(im.pixel(x, row)) - qBlue(im.pixel(x, y ? row - 1 : row));
        }
        for (const auto &gap : gaps)
            if (!positive(gap, n)) {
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
        if (!verify(QImage(argv[i]), i)) {
            std::cerr << argv[i] << '\n';
            return 1;
        }
    std::cout << "NAOMI_ROTATION_MESH_PASS\n";
}
