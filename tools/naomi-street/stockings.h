#pragma once

#include <algorithm>
#include <cmath>

namespace steps {
// Inked edges in the original Street drawings. The rings lie at tenths
// of each link, from hip (0) through knee (10) to ankle (20). Continue
// the covered side of each calf under the leg that crosses in front.
struct Stocking {
    static constexpr int width = 128;
    static constexpr int kneeRow = 300;
    struct Ring {
        double left, right;
        double at(double u) const { return std::lerp(left, right, u); }
    };
    static Ring section(int pose, bool left, double z) {
        static constexpr Ring rings[3][2][21] = {
            {{{400,531},{400,531},{400,529},{399,522},{400,515},{401,506},{403,499},
              {404,492},{404,485},{401,480},{395,475},{383,466},{373,461},{363,454},
              {356,442},{353,441},{350,432},{348,420},{346,410},{345,402},{345,398}},
             {{518,668},{506,656},{497,642},{485,629},{475,613},{466,593},{456,571},
              {445,549},{435,530},{427,513},{416,497},{397,484},{377,475},{361,465},
              {348,453},{337,435},{327,414},{317,392},{306,369},{292,350},{278,330}}},
            {{{322,461},{322,461},{323,460},{326,458},{330,453},{336,449},{342,444},
              {346,439},{349,436},{351,432},{349,430},{341,423},{331,415},{323,415},
              {321,416},{323,413},{329,408},{335,404},{341,401},{344,400},{347,398}},
             {{475,617},{479,621},{484,625},{491,629},{502,632},{514,636},{526,639},
              {538,644},{550,649},{560,655},{568,660},{567,654},{554,644},{543,637},
              {535,629},{533,620},{533,611},{534,603},{536,597},{536,594},{536,590}}},
            {{{305,446},{307,447},{312,448},{319,451},{327,453},{337,454},{348,456},
              {358,458},{367,461},{374,464},{379,464},{377,459},{372,459},{366,462},
              {366,466},{372,466},{379,464},{389,462},{398,462},{406,464},{413,466}},
             {{457,601},{457,596},{457,591},{455,584},{454,576},{454,567},{455,557},
              {456,547},{454,539},{451,532},{449,529},{448,532},{449,539},{451,542},
              {452,539},{452,532},{451,524},{449,516},{448,510},{448,506},{447,502}}}
        };
        const auto &profile = rings[pose][left ? 0 : 1];
        const double i = std::clamp(z * 10, 0., 20.);
        const int k = std::min(19, int(i));
        const double t = i - k;
        const auto cubic = [t](double a, double b, double c, double d) {
            return b + .5 * t * ((c - a) + t * (2*a - 5*b + 4*c - d + t * (3*(b-c) + d-a)));
        };
        const Ring a = profile[std::max(0, k-1)], b = profile[k], c = profile[k+1],
                   d = profile[std::min(20, k+2)];
        return {cubic(a.left, b.left, c.left, d.left), cubic(a.right, b.right, c.right, d.right)};
    }
};
} // namespace steps
