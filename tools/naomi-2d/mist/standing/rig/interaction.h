#pragma once

#include "rig.h"
#include <QPointF>
#include <algorithm>
#include <cmath>

// Координаты мыши даны в пикселях исходного холста относительно макушки.
// move собирает путь между кадрами, update интегрирует его один раз за кадр.
class Interaction {
    QPointF last;
    bool tracking = false;
    double travel = 0, still = 0;
    double energy = 0, reaction = 0, lean = 0, follow = 0;
    double manual = -1;

    static double approach(double value, double target, double dt, double tau) {
        const double next = target + (value - target) * std::exp(-dt / tau);
        return std::abs(next - target) < .0005 ? target : next;
    }

public:
    static bool contains(QPointF local) {
        const double x = local.x() / 122., y = local.y() / 86.;
        return x*x + y*y <= 1.;
    }

    void move(QPointF local) {
        if (manual >= 0 || !contains(local)) { leave(); return; }
        if (tracking) {
            const auto v = local - last;
            travel += std::hypot(v.x(), v.y());
        }
        tracking = true;
        last = local;
    }

    // Не засчитываем расстояние от точки выхода до точки повторного входа.
    void leave() { tracking = false; }

    void preview(double level) {
        manual = level < 0 ? -1 : std::clamp(level, 0., 1.);
        leave();
        travel = energy = 0;
    }

    void update(double dtSeconds) {
        if (!(dtSeconds > 0)) return;
        const double dt = dtSeconds;
        if (travel > 0) {
            // Ограничиваем вклад быстрых пересечений и скачков указателя.
            const double speed = std::min(650., travel / dt);
            const double gain = .7 + .3 * std::min(1., speed / 420.);
            energy = std::min(1., energy + speed * dt * gain / 830.);
            travel = still = 0;
        } else {
            // Короткое замедление на развороте жеста не обрывает отклик.
            const double decay = std::clamp(still + dt - .30, 0., dt);
            still += dt;
            energy = std::max(0., (energy + .4) * std::exp(-.6 * decay) - .4);
        }
        const double target = manual >= 0 ? manual : energy;
        reaction = approach(reaction, target, dt, target > reaction ? .15 : .22);
        const double direction = tracking && still < .22 && energy > 0 ?
            std::clamp(last.x() / 100., -1., 1.) : 0.;
        lean = approach(lean, direction, dt, direction == 0 ? .30 : .19);
        follow = approach(follow, reaction, dt, .26);
    }

    void apply(Controls &c) const {
        c.reaction = reaction;
        c.lean = lean;
        c.follow = follow;
    }
};
