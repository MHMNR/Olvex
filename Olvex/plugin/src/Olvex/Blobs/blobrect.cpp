#include "blobrect.hpp"
#include "blobgroup.hpp"

#include <algorithm>
#include <cmath>

BlobRect::BlobRect(QQuickItem* parent)
    : BlobShape(parent) {}

BlobRect::~BlobRect() {
    if (m_group)
        m_group->removeShape(this);
}

void BlobRect::updatePolish() {
    BlobShape::updatePolish();

    if (m_physicsActive) {
        // Check if deformation is visually imperceptible
        float totalDelta = std::abs(m_dm00 - 1.0f) + std::abs(m_dm01) + std::abs(m_dm11 - 1.0f);
        float totalVel = std::abs(m_dmVel00) + std::abs(m_dmVel01) + std::abs(m_dmVel11);

        if (totalDelta < 0.004f && totalVel < 0.05f) {
            // Snap to rest, no visible deformation
            m_dm00 = 1.0f;
            m_dm01 = 0.0f;
            m_dm11 = 1.0f;
            m_dmVel00 = m_dmVel01 = m_dmVel11 = 0.0f;
            m_smoothVelX = m_smoothVelY = 0.0f;
            m_deformMatrix = QMatrix4x4();
            emit rawDeformMatrixChanged();
            updateCenteredDeformMatrix();
            m_physicsActive = false;
        } else {
            QMetaObject::invokeMethod(
                this,
                [this]() {
                    if (m_physicsActive && m_group)
                        m_group->markShapeDirty(this);
                },
                Qt::QueuedConnection);
        }
    }
}

void BlobRect::updatePhysics() {
    if (width() <= 0 || height() <= 0) {
        if (m_physicsActive)
            checkAtRest(0.0f);
        m_hasPrevPos = false;
        return;
    }

    const QPointF p0 = mapToScene(QPointF(0, 0));
    const QPointF px = mapToScene(QPointF(1, 0)) - p0;
    const QPointF py = mapToScene(QPointF(0, 1)) - p0;
    const qreal sx = std::hypot(px.x(), px.y());
    const qreal sy = std::hypot(py.x(), py.y());
    const QPointF rawPos = mapToScene(QPointF(width() / 2.0, height() / 2.0));
    const QPointF scenePos(sx > 1e-4 ? rawPos.x() / sx : rawPos.x(),
                           sy > 1e-4 ? rawPos.y() / sy : rawPos.y());

    if (!m_hasPrevPos) {
        m_prevScenePos = scenePos;
        m_smoothVelX = m_smoothVelY = 0.0f;
        m_elapsed.start();
        m_hasPrevPos = true;
        return;
    }

    const float rawDt = static_cast<float>(m_elapsed.nsecsElapsed()) * 1e-9f;
    if (rawDt < 0.0015f) {
        // Sub-frame duplicate polish: keep m_elapsed and m_prevScenePos intact so delta is not lost
        return;
    }
    m_elapsed.restart();
    if (rawDt > 0.1f) {
        m_prevScenePos = scenePos;
        m_smoothVelX = m_smoothVelY = 0.0f;
        if (m_physicsActive)
            checkAtRest(0.0f);
        return;
    }

    const float dt = std::clamp(rawDt, 0.004f, 0.033f);
    const float rawVelX = static_cast<float>(scenePos.x() - m_prevScenePos.x()) / std::max(dt, 0.0055f);
    const float rawVelY = static_cast<float>(scenePos.y() - m_prevScenePos.y()) / std::max(dt, 0.0055f);
    m_prevScenePos = scenePos;

    // Smooth velocity against render-thread scheduling variance to prevent deformMatrix jitter
    constexpr float kVelAlpha = 0.55f;
    m_smoothVelX += (rawVelX - m_smoothVelX) * kVelAlpha;
    m_smoothVelY += (rawVelY - m_smoothVelY) * kVelAlpha;
    const float velX = m_smoothVelX;
    const float velY = m_smoothVelY;

    const float speed = std::sqrt(velX * velX + velY * velY);

    if (!m_physicsActive) {
        if (speed < 5.0f)
            return;
        m_physicsActive = true;
    }

    // Compute target deformation matrix from velocity
    // R(θ) * diag(stretch, compress) * R(θ)^T
    const float kStretchFactor = static_cast<float>(m_deformScale);
    constexpr float kMaxStretch = 0.35f;

    float target00 = 1.0f;
    float target01 = 0.0f;
    float target11 = 1.0f;

    if (speed > 5.0f) {
        const float targetStretch = 1.0f + std::min(speed * kStretchFactor, kMaxStretch);
        const float targetCompress = 1.0f / targetStretch;

        const float cosA = velX / speed;
        const float sinA = velY / speed;
        const float cos2 = cosA * cosA;
        const float sin2 = sinA * sinA;
        const float cs = cosA * sinA;

        target00 = targetStretch * cos2 + targetCompress * sin2;
        target01 = (targetStretch - targetCompress) * cs;
        target11 = targetStretch * sin2 + targetCompress * cos2;
    }

    // Underdamped spring on each matrix component
    const float kStiffness = static_cast<float>(m_stiffness);
    const float kDamping = static_cast<float>(m_damping);

    const float prev00 = m_deformMatrix(0, 0);
    const float prev01 = m_deformMatrix(0, 1);
    const float prev11 = m_deformMatrix(1, 1);

    const float accel00 = -kStiffness * (m_dm00 - target00) - kDamping * m_dmVel00;
    m_dmVel00 += accel00 * dt;
    m_dm00 += m_dmVel00 * dt;

    const float accel01 = -kStiffness * (m_dm01 - target01) - kDamping * m_dmVel01;
    m_dmVel01 += accel01 * dt;
    m_dm01 += m_dmVel01 * dt;

    const float accel11 = -kStiffness * (m_dm11 - target11) - kDamping * m_dmVel11;
    m_dmVel11 += accel11 * dt;
    m_dm11 += m_dmVel11 * dt;

    if (std::abs(m_dm00 - prev00) > 1e-4f || std::abs(m_dm01 - prev01) > 1e-4f || std::abs(m_dm11 - prev11) > 1e-4f) {
        m_deformMatrix = QMatrix4x4(m_dm00, m_dm01, 0, 0, m_dm01, m_dm11, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1);
        emit rawDeformMatrixChanged();
        updateCenteredDeformMatrix();
    }

    checkAtRest(speed);
}

void BlobRect::setTopLeftRadius(qreal r) {
    if (!qFuzzyCompare(m_topLeftRadius, r)) {
        m_topLeftRadius = r;
        emit topLeftRadiusChanged();
        if (m_group)
            m_group->markDirty();
    }
}

void BlobRect::setTopRightRadius(qreal r) {
    if (!qFuzzyCompare(m_topRightRadius, r)) {
        m_topRightRadius = r;
        emit topRightRadiusChanged();
        if (m_group)
            m_group->markDirty();
    }
}

void BlobRect::setBottomLeftRadius(qreal r) {
    if (!qFuzzyCompare(m_bottomLeftRadius, r)) {
        m_bottomLeftRadius = r;
        emit bottomLeftRadiusChanged();
        if (m_group)
            m_group->markDirty();
    }
}

void BlobRect::setBottomRightRadius(qreal r) {
    if (!qFuzzyCompare(m_bottomRightRadius, r)) {
        m_bottomRightRadius = r;
        emit bottomRightRadiusChanged();
        if (m_group)
            m_group->markDirty();
    }
}

void BlobRect::cornerRadii(float out[4]) const {
    const auto maxR = static_cast<float>(std::min(width(), height())) * 0.5f;
    const auto base = std::min(static_cast<float>(m_radius), maxR);
    out[0] = std::min(m_topRightRadius >= 0 ? static_cast<float>(m_topRightRadius) : base, maxR);
    out[1] = std::min(m_bottomRightRadius >= 0 ? static_cast<float>(m_bottomRightRadius) : base, maxR);
    out[2] = std::min(m_bottomLeftRadius >= 0 ? static_cast<float>(m_bottomLeftRadius) : base, maxR);
    out[3] = std::min(m_topLeftRadius >= 0 ? static_cast<float>(m_topLeftRadius) : base, maxR);
}

bool BlobRect::isExcluded(const BlobShape* other) const {
    for (const auto& ptr : m_exclude) {
        if (ptr == other)
            return true;
    }
    return false;
}

QQmlListProperty<BlobRect> BlobRect::exclude() {
    return QQmlListProperty<BlobRect>(
        this, nullptr, &excludeAppend, &excludeCount, &excludeAt, &excludeClear, &excludeReplace, &excludeRemoveLast);
}

void BlobRect::excludeAppend(QQmlListProperty<BlobRect>* prop, BlobRect* rect) {
    auto* self = static_cast<BlobRect*>(prop->object);
    self->m_exclude.append(rect);
    if (self->m_group)
        self->m_group->markDirty();
    emit self->excludeChanged();
}

qsizetype BlobRect::excludeCount(QQmlListProperty<BlobRect>* prop) {
    auto* self = static_cast<BlobRect*>(prop->object);
    return self->m_exclude.size();
}

BlobRect* BlobRect::excludeAt(QQmlListProperty<BlobRect>* prop, qsizetype index) {
    auto* self = static_cast<BlobRect*>(prop->object);
    return self->m_exclude.at(index);
}

void BlobRect::excludeClear(QQmlListProperty<BlobRect>* prop) {
    auto* self = static_cast<BlobRect*>(prop->object);
    if (self->m_exclude.isEmpty())
        return;
    self->m_exclude.clear();
    if (self->m_group)
        self->m_group->markDirty();
    emit self->excludeChanged();
}

void BlobRect::excludeReplace(QQmlListProperty<BlobRect>* prop, qsizetype index, BlobRect* rect) {
    auto* self = static_cast<BlobRect*>(prop->object);
    self->m_exclude[index] = rect;
    if (self->m_group)
        self->m_group->markDirty();
    emit self->excludeChanged();
}

void BlobRect::excludeRemoveLast(QQmlListProperty<BlobRect>* prop) {
    auto* self = static_cast<BlobRect*>(prop->object);
    if (self->m_exclude.isEmpty())
        return;
    self->m_exclude.removeLast();
    if (self->m_group)
        self->m_group->markDirty();
    emit self->excludeChanged();
}

void BlobRect::checkAtRest(float speed) {
    constexpr float kEpsilon = 0.002f;
    const bool atRest = std::abs(m_dm00 - 1.0f) < kEpsilon && std::abs(m_dm01) < kEpsilon &&
                        std::abs(m_dm11 - 1.0f) < kEpsilon && std::abs(m_dmVel00) < kEpsilon &&
                        std::abs(m_dmVel01) < kEpsilon && std::abs(m_dmVel11) < kEpsilon && speed < 5.0f;

    if (atRest) {
        m_dm00 = 1.0f;
        m_dm01 = 0.0f;
        m_dm11 = 1.0f;
        m_dmVel00 = 0.0f;
        m_dmVel01 = 0.0f;
        m_dmVel11 = 0.0f;
        m_deformMatrix = QMatrix4x4(); // identity
        emit rawDeformMatrixChanged();
        updateCenteredDeformMatrix();
        m_physicsActive = false;
    }
}
