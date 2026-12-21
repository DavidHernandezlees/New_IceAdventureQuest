#pragma once
#include "cocos2d.h"
#include <algorithm>

// Keep both axes in the same units. Expand scenery beyond the authored
// rectangle on wider phones or taller tablets, never crop the controls.
namespace landscape {
constexpr float width = 1280.f, height = 720.f;
constexpr float centerX = width / 2, centerY = height / 2;
constexpr const char *layoutChanged = "ice.landscape.layout";
constexpr const char *canvasName = "ice.landscape.canvas";

inline float visibleWidth() { return cocos2d::Director::getInstance()->getVisibleSize().width; }
inline float visibleHeight() { return cocos2d::Director::getInstance()->getVisibleSize().height; }
inline void configure(cocos2d::GLView *view) {
    const auto frame = view->getFrameSize();
    view->setDesignResolutionSize(width, height,
        frame.width * height >= frame.height * width
            ? ResolutionPolicy::FIXED_HEIGHT : ResolutionPolicy::FIXED_WIDTH);
}

inline cocos2d::Node *root(cocos2d::Scene *scene) {
    return scene->getChildByName(canvasName);
}
inline void followViewport(cocos2d::Node *node, const std::function<void()> &layout) {
    layout();
    auto resize = cocos2d::EventListenerCustom::create(layoutChanged,
        [layout](cocos2d::EventCustom *) { layout(); });
    node->getEventDispatcher()->addEventListenerWithSceneGraphPriority(resize, node);
}
inline cocos2d::Node *attach(cocos2d::Scene *scene) {
    auto canvas = cocos2d::Node::create();
    canvas->setContentSize({width, height});
    scene->addChild(canvas, 0, canvasName);
    followViewport(canvas, [canvas] {
        canvas->setPosition((visibleWidth()-width)*.5f, (visibleHeight()-height)*.5f);
    });
    return canvas;
}

inline void cover(cocos2d::Sprite *sprite) {
    if (!sprite) return;
    followViewport(sprite, [sprite] {
        const auto s = sprite->getContentSize();
        const float scale = std::max(visibleWidth()/s.width, visibleHeight()/s.height);
        sprite->setScale(scale);
        sprite->setPosition(centerX, centerY);
    });
}

// The color layer extends into the margins. Dialog controls always use the
// same local origin as the board, including during fades and transitions.
inline cocos2d::LayerColor *shade(cocos2d::Color4B color) {
    auto holder = cocos2d::LayerColor::create(cocos2d::Color4B(0,0,0,0), width, height);
    auto dimmer = cocos2d::LayerColor::create(color);
    holder->addChild(dimmer, -1);
    followViewport(dimmer, [dimmer] {
        dimmer->setContentSize({visibleWidth(), visibleHeight()});
        dimmer->setPosition(centerX-visibleWidth()*.5f, centerY-visibleHeight()*.5f);
    });
    return holder;
}
} // namespace landscape
