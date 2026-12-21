#include "MainMenuScene.h"
#include "InteriorRoom.h"
#include "Landscape.h"
#include "GameScene.h"
#include "MapFeatures.h"
#include "RewardStore.h"
#include <ctime>
#include "Interface.h"
#include "editor-support/cocostudio/CCComExtensionData.h"
#include "editor-support/cocostudio/ActionTimeline/CSLoader.h"
#include "editor-support/cocostudio/ActionTimeline/CCActionTimeline.h"
#include "editor-support/spine/SkeletonAnimation.h"
#include "ui/CocosGUI.h"
#include <algorithm>
#include <cmath>

USING_NS_CC;
namespace {
const char *mapFile = "dialog/LevelSelectScene.csb";
constexpr float trailWidth = 720;
constexpr float baseHeight = 320;
constexpr int chapterSize = 30;

void arrangeTitle(spine::SkeletonAnimation *cover) {
    // This skeleton is private to this scene. Spine applies animation offsets
    // relative to the setup pose, so the original reveal and idle loops still
    // work after moving the logo and sleigh to opposite sides of the screen.
    auto logo = cover->findBone("logo")->data;
    auto sleigh = cover->findBone("x1")->data;
    logo->x = 275;
    logo->y = 100;
    logo->scaleX = logo->scaleY = .93f;
    sleigh->x = -330;
    sleigh->y = -126;
    sleigh->scaleX = sleigh->scaleY = .78f;
    cover->setBonesToSetupPose();
    cover->setPosition(landscape::centerX, landscape::centerY);
    landscape::followViewport(cover, [cover] {
        // The 798 x 1280 snowfield fills the viewport. Its foreground group
        // keeps the same size even when more scenery is visible on a tablet.
        const float scale = std::max(landscape::visibleWidth()/796.f, landscape::visibleHeight()/1278.f);
        cover->setScale(scale);
        auto foreground = cover->findBone("xue");
        foreground->scaleX = foreground->scaleY = 1.f/scale;
        cover->updateWorldTransform();
    });
}

void blockViewport(Node *parent) {
    auto blocker = ui::Layout::create();
    blocker->setTouchEnabled(true);
    blocker->setSwallowTouches(true);
    parent->addChild(blocker);
    landscape::followViewport(blocker, [blocker] {
        const Size size(landscape::visibleWidth(),landscape::visibleHeight());
        blocker->setContentSize(size);
        blocker->setPosition({landscape::centerX - size.width/2, landscape::centerY - size.height/2});
    });
}

// Keep the first tile on screen at the bottom. Only the cloud end of the trail stretches.
class MapScrollView final : public ui::ScrollView {
public:
    CREATE_FUNC(MapScrollView);

private:
    bool init() override {
        if (!ui::ScrollView::init()) return false;
        setBounceEnabled(true);
        auto wheel = EventListenerMouse::create();
        wheel->onMouseScroll = [this](EventMouse *event) {
            const Vec2 cursor(event->getCursorX(), event->getCursorY());
            if (!isTouchEnabled() || _bePressed || event->getScrollY() == 0 ||
                !Rect(Vec2::ZERO, getContentSize()).containsPoint(convertToNodeSpace(cursor))) return;

            stopAutoScroll();
            scrollChildren({0, event->getScrollY() * 72.f});
            // Wheel events have no release event. Settle after the last notch in the gesture.
            unschedule("wheelRelease");
            scheduleOnce([this](float) {
                if (!_bePressed) startBounceBackIfNeeded();
            }, .15f, "wheelRelease");
            event->stopPropagation();
        };
        _eventDispatcher->addEventListenerWithSceneGraphPriority(wheel, this);
        return true;
    }

    void moveInnerContainer(const Vec2 &delta, bool canBounce) override {
        const float view = getContentSize().height;
        const float top = view - getInnerContainerSize().height;
        const float y = getInnerContainerPosition().y;
        const float next = clampf(y + delta.y, top - .2f * view, 0.f);
        ui::ScrollView::moveInnerContainer({0, next - y}, canBounce);
    }
};

Node *loadMapLayout() {
    auto layout = CSLoader::createNode(mapFile);
    float bottom = 0;
    for (int i = 0; i <= 4; ++i) {
        auto strip = static_cast<ui::ImageView *>(layout->getChildByName(StringUtils::format("seg%d", i)));
        const auto size = strip->getContentSize();
        strip->setPosition({size.width / 2, bottom + size.height / 2});
        // Overlap just the artwork by one texel across each join, including the repeating join.
        strip->getVirtualRenderer()->setScaleY((size.height + 1.f) / size.height);
        bottom += size.height;
    }
    return layout;
}

void bounceIcon(Node *icon, float delay) {
    float x = icon->getScaleX(), y = icon->getScaleY();
    auto scale = [x,y](float seconds, float width, float height) {
        return ScaleTo::create(seconds, x*width, y*height);
    };
    icon->runAction(RepeatForever::create(Sequence::create(DelayTime::create(delay),
        scale(.08f,1.2f,.8f), scale(.08f,.8f,1.2f), scale(.10f,1.15f,.85f),
        scale(.10f,.9f,1.1f), scale(.13f,1.1f,.9f), scale(.13f,.9f,1.1f),
        scale(.18f,1.05f,.95f), scale(.18f,1,1), nullptr)));
}

void disableTouches(Node *node) {
    if (auto widget = dynamic_cast<ui::Widget *>(node)) widget->setTouchEnabled(false);
    for (auto child : node->getChildren()) disableTouches(child);
}
}

bool MainMenuScene::init() { return initialize(0); }

MainMenuScene *MainMenuScene::world(int stage, int previousStage) {
    auto scene = new (std::nothrow) MainMenuScene;
    if (scene && scene->initialize(stage, previousStage)) {
        scene->autorelease();
        return scene;
    }
    CC_SAFE_DELETE(scene);
    return nullptr;
}

bool MainMenuScene::initialize(int stage, int previousStage) {
    if (!Scene::init()) return false;
    canvas = landscape::attach(this);
    gameUI::music(true);
    if (stage) map(stage, previousStage);
    else title();
    auto key = EventListenerKeyboard::create();
    key->onKeyReleased = [this](EventKeyboard::KeyCode k, Event *) {
        if (canvas->getChildByName("costumeUnlock")) return;
        if (k != EventKeyboard::KeyCode::KEY_ESCAPE && k != EventKeyboard::KeyCode::KEY_BACK) return;
        if (features) features->back();
        else if (options) closeSettings();
        else if (scroll) title();
        else Director::getInstance()->end();
    };
    _eventDispatcher->addEventListenerWithSceneGraphPriority(key, this);
    return true;
}

void MainMenuScene::title() {
    overlay = nullptr;
    cycles = nullptr;
    fog = nullptr;
    sceneryData = nullptr;
    unschedule(CC_SCHEDULE_SELECTOR(MainMenuScene::refreshWallet));
    scroll = nullptr;
    canvas->removeAllChildren();
    auto cover = spine::SkeletonAnimation::createWithJsonFile(
        "spine/fengmian_logo.json", "spine/fengmian_logo.atlas");
    arrangeTitle(cover);
    canvas->addChild(cover);
    auto reveal = cover->setAnimation(0, "show", false);
    cover->setAnimation(1, "start", false);
    cover->setTrackCompleteListener(reveal, [cover](spTrackEntry *) {
        cover->setAnimation(1, "start2", true);
    });

    const std::string file = "dialog/FirstScene_0.csb";
    auto layout = CSLoader::createNode(file);
    // The Play timeline ends at local (360, 200).
    layout->setPosition(555, -6);
    canvas->addChild(layout);
    auto intro = CSLoader::createTimeline(file);
    layout->runAction(intro);
    intro->setAnimationEndCallFunc("active", [intro] { intro->play("last", true); });
    intro->play("active", false);
    auto play = static_cast<ui::Button *>(layout->getChildByName("btnPlay"));
    play->addClickEventListener([this, play](Ref *) {
        play->setTouchEnabled(false);
        gameUI::effect("Click-Button");
        if (playCostumeUnlock(this)) return;
        int stage = gameUI::unlocked();
        if (stage == 1) gameUI::go(GameScene::createStage(1));
        else map(stage);
    });
}

Vec2 MainMenuScene::positionFor(int slot) const {
    int index = slot - 1;
    return stops[index % stops.size()] + Vec2(0,(index / stops.size()) * cycleHeight);
}

void MainMenuScene::centerOn(int slot) {
    float limit = scroll->getInnerContainerSize().height - viewHeight;
    scroll->stopAutoScroll();
    scroll->setInnerContainerPosition({0, -clampf(positionFor(slot).y - viewHeight / 3, 0, limit)});
}

void MainMenuScene::sizeMap() {
    // Keep the same map location under the centre of a resized window.
    if (viewHeight == landscape::visibleHeight()) return;
    const float oldCenter = viewHeight/2 - scroll->getInnerContainerPosition().y;
    viewHeight = landscape::visibleHeight();
    scroll->stopAutoScroll();
    scroll->setPosition({landscape::centerX-trailWidth/2, landscape::centerY-viewHeight/2});
    scroll->setContentSize({trailWidth, viewHeight});
    const int preview = std::min(lastSlot,frontier+4);
    const float height = std::max(viewHeight, std::floor(positionFor(preview).y) + viewHeight*2/3);
    scroll->setInnerContainerSize({trailWidth,height});
    scroll->setInnerContainerPosition({0,-clampf(oldCenter-viewHeight/2,0,height-viewHeight)});
    // The portrait cloud is taller than the landscape viewport. Keep its
    // lower edge above the playable route, including the last campaign stop.
    const float cloudBase = std::max(positionFor(preview).y,positionFor(frontier).y+130.f);
    fog->setPosition(trailWidth/2,cloudBase+fog->getContentSize().height/2);
}

void MainMenuScene::map(int stage, int previousStage) {
    scroll = nullptr;
    canvas->removeAllChildren();
    unlocked = gameUI::unlocked();
    stagesBySlot.clear();
    stops.clear();
    frontier = gameUI::mapSlot(unlocked);
    totalStars = 0;
    chapterStars.clear();
    stageStars.assign(unlocked+1,0);
    for (int i = 1; i <= gameUI::levelCount(); ++i) {
        int slot = gameUI::mapSlot(i);
        stagesBySlot.emplace(slot,i);
        if (i <= unlocked) {
            int stars = gameUI::best(i,"stars");
            stageStars[i] = stars;
            totalStars += stars;
            chapterStars[(slot-1)/chapterSize] += stars;
        }
    }
    lastSlot = stagesBySlot.rbegin()->first;
    auto layout = loadMapLayout();
    cycleHeight = 0;
    for (int i = 1; i <= 4; ++i) {
        auto segment = layout->getChildByName(StringUtils::format("seg%d", i));
        auto markers = segment->getChildByName("level");
        for (auto marker : markers->getChildren())
            stops.push_back(layout->convertToNodeSpace(marker->convertToWorldSpace(Vec2::ZERO)));
        cycleHeight += segment->getContentSize().height;
    }

    // Frame the original route with a snowfield and two rails of controls.
    // No marker is covered by a button, even where the path turns sideways.
    auto snow = Sprite::create("images/background/bg_1.jpg", Rect(0,590,720,690));
    canvas->addChild(snow);
    landscape::cover(snow);
    for (float x : {20.f, 1020.f})
        gameUI::panel(canvas,x,38,240,644,Color4F(.025f,.20f,.41f,.48f),44);
    scroll = MapScrollView::create();
    scroll->setDirection(ui::ScrollView::Direction::VERTICAL);
    scroll->setScrollBarEnabled(false);
    canvas->addChild(scroll);
    auto inner = scroll->getInnerContainer();
    cycles = Node::create();
    inner->addChild(cycles);

    showingCloudPreview = false;
    fog = layout->getChildByName("maplock");
    fog->retain();
    fog->removeFromParent();
    inner->addChild(fog,3);
    fog->release();
    viewHeight = 0;
    landscape::followViewport(scroll,[this] { sizeMap(); });
    centerOn(gameUI::mapSlot(stage));
    fog->setVisible(true);
    fog->setCascadeOpacityEnabled(true);
    fog->setOpacity(255);
    static_cast<ui::Widget *>(fog)->setTouchEnabled(false);

    const std::string markerFile = "effect/ani_mark_top.csb";
    auto current = CSLoader::createNode(markerFile);
    inner->addChild(current,2);
    auto loop = CSLoader::createTimeline(markerFile);
    current->runAction(loop);
    loop->play("animation0",true);
    Vec2 target = positionFor(frontier) + Vec2(0,40);
    current->setPosition(target);
    if (previousStage > 0 && previousStage + 1 == unlocked) {
        Vec2 start = positionFor(gameUI::mapSlot(previousStage)) + Vec2(0,40);
        if (std::abs(target.y-start.y) < viewHeight) {
            current->setPosition(start);
            current->runAction(EaseSineInOut::create(MoveTo::create(1,target)));
        }
    }
    int firstCycle = int(std::max(0.f, -inner->getPositionY() - baseHeight) / cycleHeight);
    populateCycle(layout,firstCycle);
    updateMap();
    scroll->addEventListener([this](Ref *, ui::ScrollView::EventType type) {
        if (scroll && type == ui::ScrollView::EventType::CONTAINER_MOVED) updateMap();
    });
    // Let the scroll view own each gesture, even when it starts on a marker.
    scroll->addTouchEventListener([this](Ref *, ui::Widget::TouchEventType type) {
        if (options || features || !scroll) return;
        if (type == ui::Widget::TouchEventType::BEGAN) { dragging = false; return; }
        if (type == ui::Widget::TouchEventType::MOVED) {
            dragging |= scroll->getTouchMovePosition().distance(scroll->getTouchBeganPosition()) > 12;
            return;
        }
        if (type != ui::Widget::TouchEventType::ENDED || dragging) return;
        auto point = scroll->getInnerContainer()->convertToNodeSpace(scroll->getTouchEndPosition());
        int cycle = std::max(0, static_cast<int>((point.y - stops.front().y + 48) / cycleHeight));
        for (int i = 0; i < static_cast<int>(stops.size()); ++i) {
            int slot = cycle * static_cast<int>(stops.size()) + i + 1;
            auto it = stagesBySlot.find(slot);
            if (it == stagesBySlot.end() || it->second > unlocked) continue;
            auto p = positionFor(slot);
            if (Rect(p.x - 69, p.y - 39, 138, 78).containsPoint(point)) {
                gameUI::effect("Click-Button");
                scroll->stopAutoScroll();
                _eventDispatcher->pauseEventListenersForTarget(this,true);
                auto tile = cycles->getChildByTag(cycle);
                for (int segment=1; tile && segment<=4; ++segment) {
                    auto levels = tile->getChildByName(StringUtils::format("seg%d",segment))->getChildByName("level");
                    if (auto stop = levels->getChildByTag(slot)) {
                        stop->runAction(Sequence::create(ScaleBy::create(.07f,.90f),
                            ScaleBy::create(.11f,1/.90f),nullptr));
                        break;
                    }
                }
                int selected = it->second;
                runAction(Sequence::create(DelayTime::create(.18f),CallFunc::create([selected] {
                    gameUI::go(GameScene::createStage(selected));
                }),nullptr));
                return;
            }
        }
    });

    overlay = CSLoader::createNode("dialog/LevelSelect.csb");
    for (auto child : overlay->getChildren()) child->setVisible(false);
    canvas->addChild(overlay);
    overlay->getChildByName("coin_bar")->setPosition(140,641);
    overlay->getChildByName("btnDaily")->setPosition(140,468);
    overlay->getChildByName("btn_onetime")->setPosition(140,312);
    overlay->getChildByName("btn_video")->setPosition(140,151);
    overlay->getChildByName("stars_bar")->setPosition(1140,641);
    overlay->getChildByName("btn_pets")->setPosition(1140,303);
    overlay->getChildByName("btn_map")->setPosition(1085,115);
    overlay->getChildByName("btn_setting")->setPosition(1195,115);
    auto bind = [this](Node *parent, const char *id, MapPage page) {
        auto button = static_cast<ui::Button *>(parent->getChildByName(id));
        button->setVisible(true);
        button->setTouchEnabled(true);
        button->setPressedActionEnabled(true);
        button->addClickEventListener([this,page](Ref *) {feature(page);});
    };
    auto daily = overlay->getChildByName("btnDaily");
    daily->setVisible(true);
    bounceIcon(daily,2.8f);
    bind(daily,"_btn_daily",MapPage::Daily);
    if (gameUI::mapSlot(unlocked)<5) {
        auto b=static_cast<ui::Button *>(daily->getChildByName("_btn_daily"));
        b->loadTextures("images/plist/UI/daily1Lock.png","images/plist/UI/daily1Lock.png","",ui::Widget::TextureResType::PLIST);
    }
    if (market::videoAvailable()) {
        bind(overlay,"btn_video",MapPage::Video);
        bounceIcon(overlay->getChildByName("btn_video"),2.4f);
    }
    bind(overlay,"btn_onetime",MapPage::Shop);
    bind(overlay,"btn_pets",MapPage::Pets);
    bind(overlay,"coin_bar",MapPage::Coins);
    bind(overlay->getChildByName("coin_bar"),"btn_plus",MapPage::Coins);
    auto pets = static_cast<ui::Button *>(overlay->getChildByName("btn_pets"));
    bounceIcon(overlay->getChildByName("btn_onetime"),2.2f);
    bounceIcon(pets,2.6f);
    auto design=InteriorRoom::mapButton([this]{feature(MapPage::Interior);});
    design->setPosition({1140,465});
    overlay->addChild(design,1);
    bounceIcon(design,3.2f);
    if (gameUI::mapSlot(unlocked)<6)
        pets->loadTextures("pets/ui/petsLock.png","pets/ui/petsLock.png","",ui::Widget::TextureResType::PLIST);
    auto pin = static_cast<ui::Button *>(overlay->getChildByName("btn_map"));
    pin->setVisible(true);
    pin->setPressedActionEnabled(true);
    pin->addClickEventListener([this](Ref *) { if (!options && !features) showChapters(); });
    auto stars = static_cast<ui::Button *>(overlay->getChildByName("stars_bar"));
    stars->setVisible(true);
    stars->setPressedActionEnabled(true);
    updateStarBar(stars);
    stars->addClickEventListener([this](Ref *) { if (!options && !features) showStarProgress(); });
    auto setting = static_cast<ui::Button *>(overlay->getChildByName("btn_setting"));
    setting->setVisible(true);
    setting->setPressedActionEnabled(true);
    setting->addClickEventListener([this](Ref *) { if (!options && !features) settings(); });
    int seen = UserDefault::getInstance()->getIntegerForKey("map.seenPetUnlock",0);
    bool newPet = std::any_of(ice::petUnlocks.begin(),ice::petUnlocks.end(),
        [this,seen](int milestone) { return milestone > seen && milestone <= frontier; });
    pets->getChildByName("reminder")->setVisible(newPet);
    refreshWallet(0);
    schedule(CC_SCHEDULE_SELECTOR(MainMenuScene::refreshWallet),1.f);
}

void MainMenuScene::refreshWallet(float) {
    if (!overlay) return;
    auto label = static_cast<ui::Text *>(overlay->getChildByName("coin_bar")->getChildByName("lbl_coin"));
    label->setString(std::to_string(market::wallet().gold));
    auto badge = static_cast<ui::ImageView *>(overlay->getChildByName("btnDaily")->getChildByName("imgOk"));
    badge->setTouchEnabled(false);
    badge->setVisible(gameUI::mapSlot(unlocked)>=5 && market::wallet().nextDay(ice::localDay(std::time(nullptr)))>=0);
    badge->getChildByName("lbtime")->setVisible(false);
}

void MainMenuScene::feature(MapPage page) {
    if (options || features) return;
    gameUI::effect("Click-Button");
    features = MapFeatures::open(page,gameUI::mapSlot(unlocked),[this] {
        features->removeFromParent();
        features=nullptr;
        scroll->setTouchEnabled(true);
        refreshWallet(0);
    });
    if (features) {
        if (page == MapPage::Pets && frontier >= ice::petUnlocks[0]) {
            UserDefault::getInstance()->setIntegerForKey("map.seenPetUnlock",frontier);
            UserDefault::getInstance()->flush();
            overlay->getChildByName("btn_pets")->getChildByName("reminder")->setVisible(false);
        }
        pauseMap();
        canvas->addChild(features,5);
    }
}

void MainMenuScene::populateCycle(Node *layout, int cycle) {
    disableTouches(layout);
    layout->setTag(cycle);
    layout->setPositionY(cycle * cycleHeight);
    layout->getChildByName("seg0")->setVisible(cycle == 0);
    if (auto extraFog = layout->getChildByName("maplock")) extraFog->removeFromParent();
    int slot = cycle * static_cast<int>(stops.size());
    for (int i = 1; i <= 4; ++i) {
        auto segment = layout->getChildByName(StringUtils::format("seg%d", i));
        for (auto marker : segment->getChildByName("level")->getChildren()) {
            marker->setTag(++slot);
            if (slot > lastSlot) { marker->setVisible(false); continue; }
            auto entry = stagesBySlot.find(slot);
            bool open = entry != stagesBySlot.end() && entry->second <= unlocked;
            int stars = open ? stageStars[entry->second] : 0;
            auto button = static_cast<ui::Button *>(marker->getChildByName("btn"));
            if (!open) button->loadTextureNormal("images/plist/map/level_icon_0_locked.png", ui::Widget::TextureResType::PLIST);
            marker->getChildByName("key")->setVisible(slot >= 2 && slot <= 7 && slot >= frontier);
            auto label = static_cast<ui::TextBMFont *>(marker->getChildByName("lbl_level"));
            label->setVisible(open);
            if (open) label->setString(gameUI::stageLabel(entry->second));
            for (int n = 1; n <= 3; ++n)
                marker->getChildByName(StringUtils::format("star%d", n))->setVisible(n == stars);
        }
    }
    cycles->addChild(layout);
}

void MainMenuScene::updateMap() {
    auto inner = scroll->getInnerContainer();
    float bottom = -inner->getPositionY();
    const float limit = scroll->getInnerContainerSize().height - viewHeight;
    const bool preview = bottom > limit + .01f;
    if (showingCloudPreview != preview) {
        showingCloudPreview = preview;
        fog->stopAllActions();
        if (preview) fog->runAction(FadeTo::create(.3f, 125));
        else fog->setOpacity(255);
    }
    int first = int(std::max(0.f,bottom-baseHeight) / cycleHeight);
    // The terrain continues under the cloud even after the final playable marker.
    int last = int(std::max(0.f,bottom+viewHeight-baseHeight)/cycleHeight);
    for (ssize_t i = cycles->getChildrenCount(); i > 0; --i) {
        auto child = cycles->getChildren().at(i-1);
        if (child->getTag() < first || child->getTag() > last) child->removeFromParent();
    }
    for (int cycle = first; cycle <= last; ++cycle) {
        auto tile = cycles->getChildByTag(cycle);
        if (!tile) {
            tile = loadMapLayout();
            populateCycle(tile,cycle);
        }
        for (int i=1; i<=4; ++i) {
            auto anchors = tile->getChildByName(StringUtils::format("seg%d",i))->getChildByName("ani");
            for (auto anchor : anchors->getChildren()) {
                float y = inner->convertToNodeSpace(anchor->convertToWorldSpace(Vec2::ZERO)).y;
                if (y < bottom-350 || y > bottom+viewHeight+350) {
                    if (anchor->getChildrenCount()) anchor->removeAllChildren();
                    continue;
                }
                if (anchor->getChildrenCount()) continue;
                auto meta = static_cast<cocostudio::ComExtensionData *>(
                    anchor->getComponent(cocostudio::ComExtensionData::COMPONENT_NAME));
                if (!meta) continue;
                if (!sceneryData)
                    sceneryData = spine::SkeletonAnimation::createWithJsonFile(
                        "spine/map_animation.json","spine/map_animation.atlas");
                auto owner = static_cast<spine::SkeletonAnimation *>(sceneryData.get());
                auto actor = spine::SkeletonAnimation::createWithData(owner->getSkeleton()->data);
                actor->setUserObject(owner); // Keep shared atlas and attachments alive through actor teardown.
                actor->setAnimation(0,meta->getCustomProperty(),true);
                anchor->addChild(actor);
            }
        }
    }
}

void MainMenuScene::pauseMap() {
    scroll->stopAutoScroll();
    const float top = viewHeight - scroll->getInnerContainerSize().height;
    scroll->setInnerContainerPosition({0, clampf(scroll->getInnerContainerPosition().y, top, 0.f)});
    scroll->setTouchEnabled(false);
}

void MainMenuScene::openOverlay() {
    options = landscape::shade(Color4B(8,34,57,210));
    canvas->addChild(options,5);
    pauseMap();
    blockViewport(options);
}

void MainMenuScene::showChapters() {
    gameUI::effect("Click-Button");
    openOverlay();
    gameUI::panel(options,140,70,1000,580,Color4F(.04f,.19f,.35f,.98f));
    gameUI::label(options,gameUI::tr("map"),45,640,602);
    auto drawer = CSLoader::createNode("dialog/MapDlgNew.csb");
    options->addChild(drawer);
    auto close = static_cast<ui::Button *>(drawer->getChildByName("btn_close"));
    close->setPosition({1110,614});
    close->addClickEventListener([this](Ref *) { closeSettings(); });
    auto list = static_cast<ui::ScrollView *>(drawer->getChildByName("scroll"));
    constexpr int columns = 4;
    constexpr float cellWidth = 240, cellHeight = 224;
    list->setPosition({160,100});
    list->setClippingEnabled(true);
    list->setContentSize({columns*cellWidth,2*cellHeight});
    // Only show chapters with playable entries, plus the next locked chapter.
    std::vector<int> chapters;
    for (auto it = stagesBySlot.begin(); it != stagesBySlot.end();) {
        int chapter = (it->first-1)/chapterSize;
        chapters.push_back(chapter);
        if (it->first > frontier) break;
        it = stagesBySlot.upper_bound((chapter+1)*chapterSize);
    }
    const auto rows = (chapters.size()+columns-1)/columns;
    const float height = std::max(list->getContentSize().height,cellHeight*rows);
    const float left = rows == 1 ? (columns-chapters.size())*cellWidth/2 : 0;
    const float top = rows == 1 ? height-cellHeight/2 : height;
    list->setInnerContainerSize({columns*cellWidth,height});
    for (size_t i=0; i<chapters.size(); ++i) {
        int chapter = chapters[i], start = chapter*chapterSize+1;
        auto first = stagesBySlot.lower_bound(start);
        bool available = first->first <= frontier;
        auto row = CSLoader::createNode("dialog/MapNavNode.csb");
        list->getInnerContainer()->addChild(row);
        row->setPosition(left+(i%columns+.5f)*cellWidth,top-(i/columns+.5f)*cellHeight);
        row->getChildByName("img_lock")->setVisible(!available);
        auto button = static_cast<ui::Button *>(row->getChildByName("btn_mapnav"));
        button->setVisible(available);
        button->setPressedActionEnabled(true);
        int slot = first->first;
        button->loadTextureNormal(StringUtils::format("images/plist/mapnav/BC_landmark_symbol_%d.png",1+chapter%5),
                                  ui::Widget::TextureResType::PLIST);
        button->addClickEventListener([this,slot](Ref *) { closeSettings(); centerOn(slot); });
        auto bar = row->getChildByName("label_star");
        auto label = static_cast<ui::Text *>(bar->getChildByName("lbl_starnumber"));
        int entries = int(std::distance(first,stagesBySlot.upper_bound(start+chapterSize-1)));
        label->setString(StringUtils::format("%d/%d",chapterStars[chapter],entries*3));
        gameUI::label(row,StringUtils::format("%d-%d",start,std::min(lastSlot,start+chapterSize-1)),25,0,91);
    }
    list->jumpToBottom();
}

void MainMenuScene::updateStarBar(Node *bar) {
    int claimed = market::wallet().starChests;
    int progress = totalStars - (claimed/3)*60;
    static_cast<ui::LoadingBar *>(bar->getChildByName("progress"))->setPercent(clampf(progress*100.f/60,0,100));
    for (int i=1; i<=3; ++i) {
        auto chest = bar->getChildByName(StringUtils::format("bonus%d",i));
        chest->stopAllActions();
        chest->setOpacity(i <= claimed%3 ? 100 : 255);
        if (i == claimed%3+1 && totalStars/20 > claimed)
            chest->runAction(RepeatForever::create(Sequence::create(FadeTo::create(.55f,150),
                FadeTo::create(.55f,255),nullptr)));
    }
}

void MainMenuScene::showStarProgress() {
    gameUI::effect("Click-Button");
    openOverlay();
    gameUI::panel(options,270,150,740,420,Color4F(.04f,.19f,.35f,.98f));
    int claimed = market::wallet().starChests;
    auto chest = Sprite::create("images/new/box/sbox.png");
    chest->setScale(.92f);
    chest->setPosition(452,414);
    options->addChild(chest);
    int next = (claimed+1)*20;
    gameUI::label(options,StringUtils::format("%d / %d",totalStars,next),40,452,249);
    if (totalStars >= next)
        gameUI::button(options,gameUI::tr("claim"),810,415,260,78,[this] {
            int first = RandomHelper::random_int(0,3), second = RandomHelper::random_int(0,3);
            bool awarded = market::change([this,first,second](ice::Rewards &r) {
                return r.claimStarChest(totalStars,first,second);
            });
            if (!awarded) {
                if (!options->getChildByName("saveError"))
                    gameUI::label(options,gameUI::tr("saveError"),25,640,184)->setName("saveError");
                return;
            }
            auto bar = overlay->getChildByName("stars_bar");
            updateStarBar(bar);
            closeSettings();
            const char *items[] = {"hammer","stripe","bomb","rainbow"};
            std::string rewards = gameUI::tr(items[first])+" +1";
            if (market::wallet().starChests%3==0) rewards += "   "+gameUI::tr(items[second])+" +1";
            auto receipt = gameUI::label(overlay,rewards,32,640,651);
            receipt->enableOutline(Color4B(13,42,70,255),3);
            receipt->runAction(Sequence::create(DelayTime::create(1.5f),FadeOut::create(.35f),RemoveSelf::create(),nullptr));
        },true);
    gameUI::button(options,gameUI::tr("back"),810,totalStars>=next ? 304 : 360,260,78,[this] { closeSettings(); });
}

void MainMenuScene::closeSettings() {
    options->removeFromParent();
    options = nullptr;
    scroll->setTouchEnabled(true);
}

void MainMenuScene::settings() {
    if (options) closeSettings();
    openOverlay();
    gameUI::panel(options,190,125,900,470,Color4F(.04f,.19f,.35f,.98f));
    gameUI::label(options, gameUI::tr("settings"), 48, 640, 515);
    gameUI::button(options, gameUI::tr(gameUI::sound() ? "soundOn" : "soundOff"), 415, 335, 320, 80,
                   [this] { gameUI::toggleSound(); settings(); });
    gameUI::label(options, gameUI::tr("language"), 29, 845, 425);
    const char *ids[] = {"en", "zh-Hans", "zh-Hant", "ja"};
    const char *names[] = {"English", "ZH (CN)", "ZH (TW)", "JA"};
    for (int i = 0; i < 4; ++i) {
        std::string id = ids[i];
        gameUI::button(options, names[i], 740 + (i % 2) * 210, 335 - (i / 2) * 110, 190, 80,
                       [this, id] { gameUI::language(id); settings(); }, id == gameUI::lang());
    }
    gameUI::button(options, gameUI::tr("back"), 415, 225, 320, 80, [this] { closeSettings(); });
}

bool MainMenuScene::playCostumeUnlock(Scene *source) {
    auto canvas = landscape::root(source);
    if (canvas->getChildByName("costumeUnlock")) return true;
    auto save = UserDefault::getInstance();
    int stage = save->getIntegerForKey("original.pendingCostume", 0);
    if (stage < 1 || stage > gameUI::unlocked()) return false;
    int slot = gameUI::mapSlot(stage);
    if (slot < 3 || slot > 8) return false;

    auto overlay = Node::create();
    canvas->addChild(overlay, 100, "costumeUnlock");
    blockViewport(overlay);

    auto trees = spine::SkeletonAnimation::createWithJsonFile("spine/loading.json", "spine/loading.atlas");
    trees->setPosition(landscape::centerX, landscape::centerY);
    trees->setRotation(90);
    landscape::followViewport(trees,[trees] {
        trees->setScale(std::max(landscape::visibleWidth()/1280.f, landscape::visibleHeight()/720.f));
    });
    overlay->addChild(trees, 1);
    auto close = trees->setAnimation(0, "show_1", false);
    trees->setTrackCompleteListener(close, [overlay, trees, stage, slot](spTrackEntry *) {
        overlay->scheduleOnce([overlay, trees, stage, slot](float) {
            const std::string file = "dialog/Level8OpenDlg.csb";
            auto beach = CSLoader::createNode(file);
            // Keep the animated props and penguin together, but let the
            // backdrop extend independently behind the entire reveal.
            auto background = static_cast<Sprite *>(beach->getChildByName("bg_1"));
            background->retain();
            background->removeFromParent();
            overlay->addChild(background);
            background->release();
            landscape::cover(background);
            // Leave headroom for the jump that plays with each new outfit.
            beach->setScale(.86f);
            beach->setPosition(landscape::centerX-360*.86f,-156);
            overlay->addChild(beach);
            auto penguin = spine::SkeletonAnimation::createWithJsonFile(
                "spine/Level8OpenDlg.json", "spine/Level8OpenDlg.atlas");
            beach->getChildByName("Node_1")->addChild(penguin);
            int costume = slot - 2;
            auto timeline = CSLoader::createTimeline(file);
            beach->runAction(timeline);
            timeline->play(StringUtils::format("open%d", costume), true);
            auto reveal = trees->setAnimation(0, "show_2", false);
            trees->setTrackCompleteListener(reveal, [trees](spTrackEntry *) { trees->setVisible(false); });
            auto change = penguin->setAnimation(0, StringUtils::format("%d_huanzhuang", costume), false);
            penguin->setTrackCompleteListener(change, [overlay, stage](spTrackEntry *) {
                overlay->scheduleOnce([stage](float) {
                    auto save = UserDefault::getInstance();
                    int seen = save->getIntegerForKey("original.seenCostumes", 0);
                    save->setIntegerForKey("original.seenCostumes", seen | (1 << gameUI::mapSlot(stage)));
                    save->setIntegerForKey("original.pendingCostume", 0);
                    save->flush();
                    gameUI::go(MainMenuScene::world(stage, stage - 1));
                }, .2f, "finishCostumeUnlock");
            });
        }, 0.f, "openCostumeBeach");
    });
    return true;
}
