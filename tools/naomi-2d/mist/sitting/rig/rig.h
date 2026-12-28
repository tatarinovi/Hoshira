#pragma once

#include <QImage>
#include <QString>
#include <memory>

struct Controls {
    double breath = 1, blink = 1, head = 1, hair = 1, leg = 1;
};

class Rig {
public:
    static constexpr int width = 1024, height = 1920, fps = 30, seconds = 8;
    explicit Rig(const QString &source);
    QImage draw(double seconds, const Controls &controls, bool wire = false) const;
    void check(const QString &out) const;

private:
    struct Data;
    std::shared_ptr<const Data> data;
};

int showViewer(int argc, char **argv, Rig &rig);
