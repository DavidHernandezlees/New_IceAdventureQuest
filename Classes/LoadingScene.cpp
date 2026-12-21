#include "LoadingScene.h"
#include "Landscape.h"
#include "Interface.h"
#include "MainMenuScene.h"
#include "editor-support/cocostudio/ActionTimeline/CSLoader.h"
#include <algorithm>

using namespace cocos2d;

namespace {
// Only the initial scene uses this callback key. It lets onExit cancel callbacks.
const char* const preloadKey = "ice-adventure.boot-textures";
constexpr float fillPerSecond = 100.0f;
}

bool LoadingScene::init() {
    if (!Scene::init()) return false;

    const auto data = FileUtils::getInstance()->getDataFromFile("dialog/SplashScene.csb");
    auto layout = data.isNull() ? nullptr : CSLoader::createNode(data);
    if (layout) {
        bar = dynamic_cast<ui::LoadingBar*>(layout->getChildByName("loadingbar"));
    }
    if (!bar) {
        CCLOG("LoadingScene: missing SplashScene.csb or its loadingbar widget");
        return false;
    }

    auto canvas = landscape::attach(this);
    auto snow = Sprite::create("images/background/bg_1.jpg");
    if (snow) {
        canvas->addChild(snow, -2);
        landscape::cover(snow);
    }
    // Use the original character artwork and progress widgets independently.
    // The image is cropped only at the sky and snow below the sleigh.
    canvas->addChild(layout);
    layout->setAnchorPoint(Vec2::ZERO);
    layout->setPosition(Vec2::ZERO);
    layout->setContentSize({landscape::width,landscape::height});
    if (auto art = layout->getChildByName("loadingScene_1")) {
        art->setAnchorPoint({.5f,.5f});
        art->setPosition(308,338);
        art->setScale(.79f);
    }
    for (auto part : {layout->getChildByName("Image_2"), static_cast<Node *>(bar)}) {
        if (!part) continue;
        part->setAnchorPoint({.5f,.5f});
        part->setPosition(940,221);
        part->setScale(1.12f);
    }
    auto logo = gameUI::picture(canvas, "title-logo.png", 940,436,510);
    if (!logo) {
        auto heading = gameUI::label(canvas, "Ice Adventure Quest", 46, 940, 436);
        heading->enableOutline(Color4B(14,89,165,255), 4);
    }
    bar->setPercent(0.0f);

    textures = {
        "spine/fengmian_logo.webp", "images/plist/img_candy.webp", "images/plist/img_target.webp",
        "images/plist/img_atlas2.webp", "images/plist/map.webp", gameUI::boardBackground(1)
    };
    scheduleUpdate();
    return true;
}

void LoadingScene::update(float dt) {
    // Reaching here on the following frame lets the full bar be drawn once.
    if (displayedPercent >= 100.0f) {
        unscheduleUpdate();
        Director::getInstance()->replaceScene(MainMenuScene::create());
        return;
    }

    if (!waiting && !failed && completed < textures.size()) {
        loadNextTexture();
    }
    const float actualPercent = textures.empty() ? 100.0f : 100.0f * completed / textures.size();
    displayedPercent = std::min(actualPercent, displayedPercent + fillPerSecond * dt);
    bar->setPercent(displayedPercent);
}

void LoadingScene::loadNextTexture() {
    // A cached image can call back immediately, so set waiting before requesting it.
    waiting = true;
    auto cache = Director::getInstance()->getTextureCache();
    cache->addImageAsync(textures[completed], [this](Texture2D* texture) {
        waiting = false;
        if (texture) {
            ++completed;
        } else {
            CCLOG("LoadingScene: could not load %s", textures[completed].c_str());
            failed = true;
            showRetry();
        }
    }, preloadKey);
}

void LoadingScene::showRetry() {
    auto button = MenuItemLabel::create(
        Label::createWithSystemFont("Load failed - tap to retry", "sans-serif", 29),
        [this](Ref* sender) {
            static_cast<MenuItem*>(sender)->setEnabled(false);
            landscape::root(this)->getChildByName("retryMenu")->removeFromParent();
            failed = false; // Next update retries the same texture.
        });
    auto menu = Menu::create(button, nullptr);
    menu->setName("retryMenu");
    menu->setPosition(940.0f, 122.0f);
    landscape::root(this)->addChild(menu, 1);
}

void LoadingScene::onExit() {
    Director::getInstance()->getTextureCache()->unbindImageAsync(preloadKey);
    Scene::onExit();
}
