#include "MapFeatures.h"
#include "Landscape.h"
#include "InteriorRoom.h"
#include "Interface.h"
#include "RewardStore.h"
#include "editor-support/cocostudio/ActionTimeline/CSLoader.h"
#include "editor-support/spine/SkeletonAnimation.h"
#include "ui/CocosGUI.h"
#include "audio/include/AudioEngine.h"
#include <algorithm>
#include <ctime>

USING_NS_CC;
namespace {
using gameUI::tr;
using landscape::centerX;
using landscape::centerY;
constexpr float petFeet=181;
constexpr float petScale=.63f;
constexpr float actionX=1165;
float actionY(int action) { return 514.f-154.f*action; }

void card(Node *root,const std::string &title) {
    gameUI::panel(root,96,53,1088,610,Color4F(.025f,.15f,.33f,.93f),40);
    gameUI::panel(root,100,62,1080,600,Color4F(.46f,.87f,1,1),38);
    gameUI::panel(root,106,68,1068,588,Color4F(.055f,.32f,.61f,1),32);
    auto heading=gameUI::label(root,title,48,centerX,603);
    heading->enableOutline(Color4B(10,52,112,255),3);
    heading->setScale(std::min(1.f,440.f/std::max(1.f,heading->getContentSize().width)));
}
// These CSB groups have zero size. Align the group by its visible base
// artwork so the children, their touch targets and their offsets stay together.
void centerGroup(Node *group,const char *art,float x,float y,float scale) {
    group->setScale(scale);
    group->setPosition(Vec2(x,y)-group->getChildByName(art)->getPosition()*scale);
}
ui::Button *button(Node *root,const std::string &name) {
    return static_cast<ui::Button *>(root->getChildByName(name));
}
void bindButton(Node *root,const std::string &name,std::function<void()> fn) {
    auto b=button(root,name);
    b->setTouchEnabled(true);
    b->setPressedActionEnabled(true);
    b->addClickEventListener([fn](Ref *) { gameUI::effect("Click-Button"); fn(); });
}
void caption(Node *root,const std::string &name,const std::string &text,float maxWidth=0) {
    auto label=static_cast<ui::Text *>(root->getChildByName(name));
    label->setFontName(gameUI::font());
    label->setString(text);
    if (maxWidth>0)
        label->setScale(std::min(1.f,maxWidth/std::max(1.f,label->getContentSize().width)));
}
std::string number(int n) { return std::to_string(n); }
std::string unlock(int n) { return tr("unlockAt")+" "+number(n); }
const char *icons[]={"Item_1.png","Item_2.png","Item_line.png","Item_3.png"};
void prize(Node *root, ice::Prize p) {
    root->setVisible(true);
    root->getChildByName("energy")->setVisible(false);
    root->getChildByName("coin")->setVisible(p.item==8);
    auto icon=static_cast<Sprite *>(root->getChildByName("booster"));
    icon->setVisible(p.item!=8);
    if (p.item!=8) icon->setSpriteFrame(std::string("images/plist/img_atlas2/")+icons[p.item-4]);
    caption(root,"count","x"+number(p.count));
}
}
MapFeatures *MapFeatures::open(MapPage page,int stage,std::function<void()> close) {
    auto f=new (std::nothrow) MapFeatures;
    if (!f || !f->init()) { CC_SAFE_DELETE(f); return nullptr; }
    f->autorelease(); f->stage=stage; f->close=std::move(close);
    f->setContentSize({landscape::width,landscape::height});
    f->show(page);
    landscape::followViewport(f,[f] { f->fitViewport(); });
    if (page!=MapPage::Interior) f->schedule(CC_SCHEDULE_SELECTOR(MapFeatures::refresh),0.5f);
    return f;
}
void MapFeatures::fitViewport() {
    const float w=landscape::visibleWidth(),h=landscape::visibleHeight();
    shade->setContentSize({w,h});
    shade->setPosition(centerX-w/2,centerY-h/2);
    if (page!=MapPage::Pets || !layout) return;
    auto bg=layout->getChildByName("bg");
    const auto size=bg->getContentSize();
    const float scale=std::max(w/size.width,h/size.height);
    // Keep the original floor beneath the pet while cropping the three
    // activity backgrounds. Clamp the offset to the image's spare height.
    const float spare=std::max(0.f,(size.height*scale-h)/2);
    const float floorOffset=petFeet+(size.height*.5f-1280.f/3)*scale-centerY;
    bg->setScale(scale);
    bg->setPosition(centerX,centerY+clampf(floorOffset,-spare,spare));
}
void MapFeatures::back() {
    if (page==MapPage::Interior && static_cast<InteriorRoom *>(layout)->goBack()) return;
    if(page==MapPage::Video) market::leaveVideo();
    if (page==MapPage::Supplies) {show(fromPet ? MapPage::Pets : MapPage::Shop); return;}
    if (page==MapPage::Coins && coinsFromShop) {coinsFromShop=false; show(MapPage::Shop);return;}
    auto returnToMap=close;
    returnToMap();
}
void MapFeatures::note(const std::string &s) {
    if (!notice) return;
    notice->setString(s);
    float w=notice->getContentSize().width;
    notice->setScale(w>660 ? 660/w : 1);
}
void MapFeatures::show(MapPage next) {
    removeAllChildren();
    layout=nullptr; notice=nullptr; penguin=nullptr; baseHat=nullptr; feedback.clear(); page=next;
    // Keep this parent at (0,0). Only the scrim extends outside the design
    // rectangle. It absorbs taps that would otherwise activate the map.
    auto blocker=ui::Layout::create();
    blocker->setAnchorPoint(Vec2::ZERO);
    blocker->setBackGroundColorType(ui::Layout::BackGroundColorType::SOLID);
    blocker->setBackGroundColor(Color3B(13,36,68));
    blocker->setBackGroundColorOpacity(184);
    blocker->setTouchEnabled(true);
    blocker->setSwallowTouches(true);
    addChild(blocker,-1);
    shade=blocker;
    fitViewport();
    if (page==MapPage::Interior) {
        layout=InteriorRoom::create(stage,[this]{back();});
        addChild(layout);
        return;
    }
    int gate=page==MapPage::Daily ? 5 : page==MapPage::Pets ? 6 : 0;
    if (stage<gate) {
        gameUI::panel(this,centerX-300,centerY-155,600,310,Color4F(.04f,.19f,.35f,.98f));
        gameUI::label(this,unlock(gate),40,centerX,centerY+50);
        gameUI::button(this,tr("back"),centerX,centerY-70,255,78,[this]{back();});
        return;
    }
    if (page==MapPage::Supplies) {supplies(); return;}
    const char *file=page==MapPage::Daily ? "dialog/DailyBonusDlg.csb" :
        page==MapPage::Video ? "dialog/WatchVideoDlg.csb" : page==MapPage::Shop ? "dialog/BuyOnetimeDlg.csb" :
        page==MapPage::Coins ? "dialog/CoinShop.csb" : "pets/PetPlayScene.csb";
    if (page!=MapPage::Pets)
        card(this,tr(page==MapPage::Daily ? "dailyBonus" : page==MapPage::Video ? "watchVideo" :
                     page==MapPage::Shop ? "shop" : "coinPacks"));
    layout=CSLoader::createNode(file);
    addChild(layout);
    notice=gameUI::label(this,"",27,centerX,page==MapPage::Pets ? 128 : 31);
    notice->enableOutline(Color4B(20,45,72,255),3);
    if (page==MapPage::Pets) {pets(); return;}
    if (page==MapPage::Daily || page==MapPage::Video) {
        std::string spineFile=page==MapPage::Daily ? "spine/DailyBonusDlg" : "spine/WatchVideoDlg";
        auto mascot=spine::SkeletonAnimation::createWithJsonFile(spineFile+".json",spineFile+".atlas");
        layout->getChildByName("Node_1")->addChild(mascot);
        mascot->setAnimation(0,"idle",true);
    }
    auto closeButton=button(layout,"btn_close");
    closeButton->setPosition({1135,617});
    closeButton->setScale(.86f);
    bindButton(layout,"btn_close",[this]{back();});
    if (page==MapPage::Daily) {
        for (auto name:{"bg","daily_Text_3","Text_1"}) layout->getChildByName(name)->setVisible(false);
        layout->getChildByName("Node_1")->setPosition(308,326);
        auto claim=button(layout,"btn_claim");
        claim->setScale(.69f);
        claim->setPosition({800,133});
        for (int i=0;i<7;++i) {
            auto day=layout->getChildByName("day"+number(i+1));
            const Vec2 pos(i<4 ? 554.f+164*i : 636.f+164*(i-4),i<4 ? 443.f : 263.f);
            // Each lid is a sibling of its gift, not a child of it.
            auto lid=layout->getChildByName("top"+number(i+1));
            lid->setPosition(lid->getPosition()+pos-day->getPosition());
            day->setPosition(pos);
            prize(day->getChildByName("item1"),ice::dailyPrizes[i]);
            // The embedded check timeline is paused on its empty first frame.
            // Use the same atlas tick for a stable mark when reopening the dialog.
            auto mark=Sprite::createWithSpriteFrameName("images/new/item_check.png");
            mark->setName("claimedMark");
            mark->setPosition(day->getChildByName("check")->getPosition());
            day->addChild(mark,3);
        }
        bindButton(layout,"btn_claim",[this] {
            int day=ice::localDay(std::time(nullptr));
            feedback.clear();
            if (market::wallet().nextDay(day)>=0 &&
                !market::change([day](ice::Rewards &r){return r.claim(day);}))
                feedback=tr("saveError");
            refresh(0);
        });
    } else if (page==MapPage::Video) {
        market::refreshStore();
        for (auto name:{"panel_pub6_3","lbl_title","lbl_text"}) layout->getChildByName(name)->setVisible(false);
        for (int i=0;i<10;++i) layout->getChildByName("coin"+number(i))->setVisible(false);
        layout->getChildByName("Node_1")->setPosition(394,210);
        layout->getChildByName("Image_1")->setPosition(830,490);
        layout->getChildByName("img_coin")->setPosition(746,378);
        layout->getChildByName("lbl_coin")->setPosition(880,378);
        button(layout,"btn_watch")->setPosition({830,247});
        auto privacy=gameUI::button(layout,tr("adPrivacy"),830,132,280,64,[]{market::privacyOptions();});
        privacy->getParent()->setName("privacy");
        caption(layout,"lbl_coin","+"+number(ice::videoGold));
        bindButton(layout,"btn_watch",[this]{
            feedback=market::watch() ? "" : tr("serviceUnavailable");
            refresh(0);
        });
    } else if (page==MapPage::Shop) {
        market::refreshStore();
        layout->getChildByName("Image_2")->setVisible(false);
        layout->getChildByName("lbl_title")->setVisible(false);
        centerGroup(layout->getChildByName("coin_bar"),"Sprite_1",263,603,.88f);
        for (int i=0;i<2;++i) {
            auto pack=layout->getChildByName("pack"+number(i+1));
            pack->setPosition(376+528*i,376);
            caption(pack,"lbl_name",tr(i==0 ? "starterPack" : "adventurePack"));
            prize(pack->getChildByName("item1"),{8,ice::productGold[i+6]});
            for(int j=0;j<3;++j) prize(pack->getChildByName("item"+number(j+2)),{4+j,ice::bundleBoosters[i]});
            bindButton(pack,"btn_buy",[this,i]{purchase(i+6);});
        }
        gameUI::button(this,tr("supplies"),376,130,280,76,[this]{fromPet=false;show(MapPage::Supplies);});
        gameUI::button(this,tr("coinPacks"),904,130,280,76,[this]{coinsFromShop=true;show(MapPage::Coins);});
    } else {
        market::refreshStore();
        for (auto name:{"dlg_level_bg_blue_6","Image_1","Text_3","Image_3","btnRemvoead"})
            layout->getChildByName(name)->setVisible(false);
        centerGroup(layout->getChildByName("nodeTotalGold"),"Sprite_1",263,603,.88f);
        auto coins=layout->getChildByName("coins");
        coins->setPosition(Vec2::ZERO);
        for(int i=0;i<6;++i) {
            auto pack=coins->getChildByName("pack"+number(i+1));
            centerGroup(pack,"bg",376+528*(i%2),484-145*(i/2),.96f);
            caption(pack,"lbl_count",number(ice::productGold[i]),163);
            bindButton(pack,"button",[this,i]{purchase(i);});
        }
        for(int i=0;i<10;++i) layout->getChildByName("coin"+number(i))->setVisible(false);
    }
    refresh(0);
}
void MapFeatures::purchase(int index) {
    if ((index>=6 && (market::wallet().bundles & (1<<(index-6)))) ||
        market::price(index).empty()) return;
    feedback=market::buyProduct(index) ? "" : tr("serviceUnavailable");
    refresh(0);
}
void MapFeatures::refresh(float) {
    if (!layout) return;
    const auto &r=market::wallet();
    std::string status=feedback;
    if (page==MapPage::Daily) {
        const auto daily=r.dailyStatus(std::time(nullptr));
        for (int i=0;i<7;++i) {
            const bool open=daily.revealed(i);
            auto day=layout->getChildByName("day"+number(i+1));
            layout->getChildByName("top"+number(i+1))->setVisible(!open);
            day->getChildByName("daily_top_1_46")->setVisible(!open);
            day->getChildByName("daily_top_2_47")->setVisible(!open);
            auto badge=day->getChildByName("daily_panel1_50");
            badge->setOpacity(255);
            badge->setVisible(open);
            day->getChildByName("item1")->setVisible(open);
            day->getChildByName("claimedMark")->setVisible(i<daily.claimed);
            day->getChildByName("light")->setVisible(i==daily.next);
        }
        auto b=button(layout,"btn_claim");
        b->setEnabled(daily.next>=0);
        const int left=daily.secondsLeft;
        caption(b,"label",daily.next>=0 ? tr("claim") : left>0 ?
                StringUtils::format("%02d:%02d:%02d",left/3600,left/60%60,left%60) : tr("claimed"),370);
    } else if (page==MapPage::Video) {
        auto left=std::max<std::int64_t>(0,r.videoTime+3600-std::time(nullptr));
        layout->getChildByName("privacy")->setVisible(market::privacyRequired());
        bool waiting=std::string(market::status())=="serviceBusy";
        auto b=button(layout,"btn_watch");
        b->setEnabled(!left && !waiting);
        caption(b,"label",left ? StringUtils::format("%lld:%02lld",(long long)left/60,(long long)left%60) : tr("watchVideo"),250);
    } else if (page==MapPage::Shop || page==MapPage::Coins) {
        bool offers=page==MapPage::Shop;
        caption(layout->getChildByName(offers ? "coin_bar" : "nodeTotalGold"),offers ? "lbl_coin" : "lbl_totalGold",number(r.gold),152);
        for (int i=0;i<(offers?2:6);++i) {
            int index=offers ? 6+i : i;
            auto row=(offers ? layout : layout->getChildByName("coins"))->getChildByName("pack"+number(i+1));
            auto b=button(row,offers ? "btn_buy" : "button");
            auto price=market::price(index);
            bool owned=offers && (r.bundles & (1<<i));
            caption(b,offers ? "label" : "txt",owned ? tr("owned") : price.empty() ? tr("offline") : price,offers ? 358 : 200);
            b->setEnabled(!price.empty() && !owned);
        }
    }
    if ((page==MapPage::Video || page==MapPage::Shop || page==MapPage::Coins) && status.empty())
        status=tr(market::status());
    note(status);
}
void MapFeatures::supplies() {
    card(this,tr("supplies"));
    const auto &r=market::wallet();
    auto balance=gameUI::label(this,number(r.gold)+" "+tr("coins"),31,263,603);
    balance->setScale(std::min(1.f,246.f/std::max(1.f,balance->getContentSize().width)));
    auto frames=SpriteFrameCache::getInstance();
    frames->addSpriteFramesWithFile("pets/img_items.plist");
    frames->addSpriteFramesWithFile("images/plist/img_atlas2.plist");
    const char *names[]={"food","soap","hammer","stripe","bomb","rainbow"};
    for(int i=0;i<6;++i) {
        int count=i==0?r.food:i==1?r.soap:r.boosters[i-2];
        int price=i==0?ice::foodPrice:i==1?ice::washPrice:ice::boosterPrice;
        const float x=376.f+528*(i%2), y=489.f-122*(i/2);
        gameUI::panel(this,x-250,y-52,500,104,Color4F(.03f,.19f,.40f,.8f),22);
        const std::string frame=i==0 ? "pets/item/food/1.png" : i==1 ? "pets/item/wash/1.png"
                               : std::string("images/plist/img_atlas2/")+icons[i-2];
        auto icon=Sprite::createWithSpriteFrameName(frame);
        if (icon) {
            addChild(icon);
            icon->setPosition(x-202,y);
            const auto size=icon->getContentSize();
            icon->setScale(72.f/std::max(size.width,size.height));
        }
        auto label=gameUI::label(this,tr(names[i])+"  ×"+number(count),28,x-60,y);
        label->setScale(std::min(1.f,185/std::max(1.f,label->getContentSize().width)));
        gameUI::button(this,number(price)+" "+tr("coins"),x+146,y,182,75,[this,i,price]{
            bool affordable=market::wallet().gold>=price;
            bool ok=market::change([i](ice::Rewards &s){return s.buy(i);});
            show(MapPage::Supplies);
            note(tr(ok ? "received" : affordable ? "saveError" : "lowGold"));
        });
    }
    notice=gameUI::label(this,"",27,centerX,31);
    notice->enableOutline(Color4B(20,45,72,255),3);
    gameUI::button(this,tr("back"),centerX,128,225,76,[this]{back();});
}
void MapFeatures::pets() {
    for(auto child:layout->getChildren()) {
        const auto &name=child->getName();
        child->setVisible(name=="bg" || name=="pet_bar" || name=="top_bar" || name=="bottom_bar");
    }
    SpriteFrameCache::getInstance()->addSpriteFramesWithFile("pets/img_items.plist");
    auto tabs=layout->getChildByName("pet_bar");
    for(int i=0;i<5;++i) {
        auto b=button(tabs,number(i+1));
        b->setPosition({115.f,531.f-108*i});
        b->getChildByName("reminder")->setVisible(false);
        auto frame="pets/ui/pet"+number(i+1)+(stage<ice::petUnlocks[i]?"Lock":market::wallet().pet==i?"On":"Off")+".png";
        b->loadTextureNormal(frame,ui::Widget::TextureResType::PLIST);
        bindButton(tabs,number(i+1),[this,i] {
            if (stage<ice::petUnlocks[i]) {feedback=unlock(ice::petUnlocks[i]);note(feedback);return;}
            if(market::change([&](ice::Rewards &r){return r.selectPet(i,stage);})) show(MapPage::Pets);
        });
    }
    auto top=layout->getChildByName("top_bar");
    centerGroup(top,"Image_1",centerX,651,.96f);
    top->getChildByName("giftBox_7")->setVisible(false);
    auto bar=layout->getChildByName("bottom_bar");
    bar->getChildByName("bottomBg_2")->setVisible(false);
    button(bar,"back")->setPosition({115,646});
    bar->getChildByName("dress")->getChildByName("new")->setVisible(false);
    bindButton(bar,"back",[this]{back();});
    const char *actions[]={"food","wash","dress"};
    for(int i=0;i<3;++i) {
        button(bar,actions[i])->setPosition({actionX,actionY(i)});
        bindButton(bar,actions[i],[this,i]{petAction(i);});
    }
    penguin=gameUI::makePenguin(market::wallet().pet);
    penguin->setPosition(centerX,petFeet);
    penguin->setScale(petScale);
    layout->addChild(penguin);
    playPet("enter");
    selectActivity(activity);
    auto stroke=ui::Layout::create();
    stroke->setPosition({centerX-170,petFeet-10});
    stroke->setContentSize({340,410});
    stroke->setTouchEnabled(true);
    layout->addChild(stroke);
    stroke->addClickEventListener([this](Ref *) {
        playPet("touch");
    });
    gameUI::button(this,tr("supplies"),centerX,61,270,70,[this]{fromPet=true;show(MapPage::Supplies);});
    updatePet();
}
void MapFeatures::updatePet() {
    const auto &r=market::wallet();
    auto top=layout->getChildByName("top_bar");
    caption(top,"level",number(r.level));
    caption(top,"count",number(r.smiles)+" / "+number(ice::smileGoal(r.level)));
    static_cast<ui::LoadingBar*>(top->getChildByName("bar"))->setPercent(100.f*r.smiles/ice::smileGoal(r.level));
    baseHat=gameUI::setPenguinHat(penguin,r.hats[r.pet],baseHat);
    feedback=tr("food")+" ×"+number(r.food)+"     "+tr("soap")+" ×"+number(r.soap);
    note(feedback);
}
void MapFeatures::playPet(const char *clip) {
    penguin->setAnimation(0,clip,false);
    penguin->addAnimation(0,"idle1",true,0);
}

void MapFeatures::selectActivity(int next) {
    activity=next;
    auto background=static_cast<Sprite *>(layout->getChildByName("bg"));
    background->setTexture("pets/bg"+number(activity+1)+".jpg");
    fitViewport();
    const char *names[]={"food","wash","dress"};
    const char *art[]={"eat","bathe","dress"};
    auto bar=layout->getChildByName("bottom_bar");
    for(int i=0;i<3;++i) {
        auto image=std::string("pets/ui/")+art[i]+(i==activity?"On.png":"Off.png");
        button(bar,names[i])->loadTextureNormal(image,ui::Widget::TextureResType::PLIST);
    }
}

void MapFeatures::petAction(int action) {
    selectActivity(action);
    if(!market::change([&](ice::Rewards &r){return r.care(action,stage);})) {
        feedback=tr("restock");note(feedback);return;
    }
    if (action<2) {
        auto item=Sprite::createWithSpriteFrameName(action==0 ? "pets/item/food/1.png" : "pets/item/wash/1.png");
        item->setPosition(actionX,actionY(action));
        layout->addChild(item);
        item->runAction(Sequence::create(MoveTo::create(.3f,{centerX,petFeet+300*petScale}),
                                         FadeOut::create(.2f),RemoveSelf::create(),nullptr));
        if(gameUI::effectsEnabled()) cocos2d::experimental::AudioEngine::play2d(
            action==0 ? "pets/sound.pet.eat.mp3" : "pets/music.soap.use.mp3",false,.6f);
    }
    const char *animations[]={"eat","wash","dress"};
    playPet(animations[action]);
    updatePet();
}
