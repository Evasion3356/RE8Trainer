ITEM_FILES={} -- what the Mercenaries item files hold
-- Mock of the REFramework Lua API and the game objects the trainer touches,
-- followed by the test cases. Run through run_tests.py, which sets SCRIPT.
-- Every eq() prints "ok ..." or raises.
local calls,hooks,cbs,saved={}, {}, {}, nil
KEYS={} CLICK={} CHECK={} DRAW=true ptr={}
local function obj(name,m,fields) local o={_n=name,m=m or {}}
 o.addr=#ptr+1; ptr[o.addr]=o
 function o:call(n,...) calls[#calls+1]=name.."."..n; local f=self.m[n]; if type(f)=="function" then return f(...) end return f end
 function o:get_address() return self.addr end
 function o:set_field(n,v) assert(fields[n]~=nil,n) fields[n]=v end
 function o:get_field(n) return fields and fields[n] end
 function o:get_type_definition() return {is_a=function(_,t) return fields and fields.isa==t end} end
 return o end
function list(t) return obj("List",{get_Count=function() return #t end,get_Item=function(i) return t[i+1] end}) end
W={stack=5,inc=7,sub=2}
work=obj("work",{get_isHidden=false,get_itemID=4035742995,get_stackSize=function() return W.stack end,set_stackSize=function(n) W.stack=n end,get_itemCategoryHash=1053957234,
 get_includeStackSize=function() return W.inc end,set_includeStackSize=function(n) W.inc=n end,get_includeStackSizeSub=function() return W.sub end,set_includeStackSizeSub=function(n) W.sub=n end})
key=obj("key",{get_isHidden=false,get_itemID=1,get_stackSize=1,get_itemCategoryHash=290592539})
items=list{obj("i",{get_work=work}),obj("k",{get_work=key})}
FOUND=items
BAGS,LEVEL,BOOST=0,1,{}
inv=obj("inv",{getTotalStackSize=function() return BAGS end,addExtendLevel=function() LEVEL=LEVEL+1 end,get_extendLevel=function() return obj("lv",{get_value=LEVEL}) end,get_money=100,get_items=items,addMoney=function(n) MONEY=n end,findItems=function() return FOUND end})
CANDAMAGE=obj("list")
pd=obj("pd",{get_health=50.0,get_maxHealth=100.0,recoveryHealthAll=function(n) HEAL=n end},{CanDamageEvaluatorList=CANDAMAGE})
ed=obj("ed"); order=obj("order",{customLevelUp=function(h) UPS=(UPS or 0)+1 if not NOBOOST then BOOST[h]=true end end,setMoveSpeedRate=function(n) SPEED=n end}); status=obj("status",{isApplyCustomize=function(h) assert(LEVELS>0,"no upgrade levels") return BOOST[h]==true end,get_isInShop=function() return SHOP end})
LEVELS=3
custom=obj("custom") custom.get_field=function() return obj("levels",{get_Count=LEVELS}) end
cont=obj("cont",{get_characterCore=obj("core",{get_customizeWork=custom}),get_damageController=pd,get_characterOrder=order,get_characterStatus=status,get_inventory=inv})
upd=obj("upd",{get_playerContainer=cont},{isa="app.PlayerUpdaterBase"})
tr=obj("tr",{get_Position="POS",set_Position=function(p) POS=p end}); cc=obj("cc",{warp=function() WARP=true end})
go=obj("go",{get_Valid=function() return GOVALID~=false end,get_Components=function() assert(GOVALID~=false,"destroyed object") return {get_elements=function() return {obj("x"),upd} end} end,get_Transform=tr,["getComponent(System.Type)"]=cc})
ego=obj("ego",{set_TimeScale=function(n) ETS=n end})
en=obj("en",{getReferenceContainer=obj("new empty rc"),get_references=obj("rc",{get_damageController=ed}),get_GameObject=ego})
S={["app.PropsManager"]=obj("pm",{get_Player=function() return PL and go end}),["app.EnemyManager"]=obj("em",{},{EnemyList=list{en}}),
 ["app.CPManager"]=obj("cp",{get_cpPoint=9,addCP=function(n) CP=n end}),["app.InventoryManager"]=obj("im",{createAndAddItem=function(a,b) ADD={a,b} return {} end})}
READY=false HAVE=false
inv.m.hasItem=function() return HAVE end
S["app.InventoryManager"].m.createAndAddItem=function(...) ADD={...} if NOROOM~=true and ADD[1]<100 then HAVE=true end return {} end
prefab=obj("prefab",{get_Ready=function() return READY end,set_Standby=function() STANDBY=true end})
local function spec(id,cat,max,name,gun,dummy,fits) return obj("spec",{get_itemID=id,get_attachment=obj("at",{get_equipTarget=obj("et",{get_itemID=fits or 0})}),get_isDummy=dummy or false,categoryOf=obj("c",{get_hash=cat}),get_basic=obj("b",{get_maxStackSize=max,get_nameMessageID=name}),
 get_weapon=obj("w",{get_IsGunSpec=gun,get_includableItems=gun and list{obj("inc",{get_itemID=77,get_maxIncludeStackSize=8})} or nil})}) end
S["app.ItemSpecification"]=obj("is",{findPrefab=function(id) if id~=14 then return prefab end end,get_itemSpecsList=list{obj("d",{},{SpecUnits=list{
 spec(10,778879675,1,"Zed",true),spec(11,778879675,1,"Axe",false),spec(12,1053957234,1,"Ammo",false),spec(13,4025304392,5,"Bomb",false),spec(14,778879675,1,"NoPrefab",true),spec(15,778879675,1,"Zed",true),spec(16,778879675,1,"",false),spec(17,778879675,1,"Dummy",true,true),spec(10,778879675,1,"Zed",true),
 spec(30,1917607544,1,"Sight",false,false,10),spec(14,1917607544,1,"No prefab",false,false,10),spec(31,1917607544,1,"Other gun",false,false,11),
 spec(20,778879675,1,"Axe",false),spec(21,778879675,1,"Axe",false),spec(22,778879675,1,"<COLOR FF0000>#Rejected#</COLOR> Item_VillageProto_001",false)}})}})
scene=obj("scene",{set_TimeScale=function(n) TS=n end})
gun=obj("gun",{get_isPlayerEquip=true,get_work=work})
sdk={PreHookResult={SKIP_ORIGINAL="skip"},get_managed_singleton=function(n) return S[n] end,typeof=function(n) return n end,to_ptr=function(x) return x end,to_int64=function(x) return x end,
 to_float=function(x) return x end,float_to_ptr=function(x) return x end,to_managed_object=function(a) return ptr[a] end,
 find_type_definition=function(t) return {get_field=function(_,f) return {get_data=function() return f end} end,get_method=function(_,m) return {t=t,m=m,call=function(_,_,a2)
  if m=="get_MessageLanguage" then return LANGUAGE end
  if t=="app.GlobalService" then PAUSE=m=="requestPause" assert(a2=="InGamePartialNoMenu") return end if t=="app.PauseProxy" then return PAUSE==true end if t=="via.gui.message" then return a2 end return scene end} end,
  get_fields=function() local t={} for n,id in pairs{ri9999=1,ri3085=20,ri3037=21,ri3034=22} do t[#t+1]={get_name=function() return n end,is_static=function() return true end,get_data=function() return id end} end return t end} end,
 hook=function(m,a,b) hooks[m.m]={a,b} if m.m=="shoot" then SHOOTS=(SHOOTS or 0)+1 end end}
local st; thread={get_hook_storage=function() return st end}
function fire(m,args,orig) st={}; hooks[m][1](args); local r=hooks[m][2](orig(args)); return r end
json={load_file=function() return CFG end,dump_file=function(_,c) saved=c end}
log={info=function() end,error=function(m) ERR=m end}
reframework={get_game_name=function() return "re8" end,is_drawing_ui=function() return DRAW end,is_key_down=function(_,k) return KEYS[k]==true end,
 get_first_key_down=function() for k in pairs(KEYS) do return k end end}
re=setmetatable({},{__index=function(_,n) return function(a,b) local f,old=b or a,cbs[n] cbs[n]=old and function() old() f() end or f end end})
-- No draw lists here, as in REFramework's stable release: the UI falls back to plain widgets.
-- NAV is the page to open; the window is huge, so no text is wrapped.
local function xy(x,y) return function() return {x=x,y=y} end end
Vector2f={new=function(x,y) return {x=x,y=y} end}
imgui=setmetatable({ImGuiStyleVar={Alpha=0,FramePadding=11},get_window_draw_list=false,push_font_size=function() end,pop_font_size=function() end,item_size=function() end,get_window_size=xy(100000,1000),get_window_pos=xy(0,0),get_cursor_pos=xy(0,0),get_cursor_screen_pos=xy(0,0),
 get_display_size=xy(1920,1080),get_scroll_max_y=function() return 0 end,calc_text_size=function(s) return {x=#s*8,y=16} end,text_colored=function(s) imgui.text(s) end,tree_node=function() return true end,button=function(l) return l==NAV or CLICK[l] end,checkbox=function(l,v) assert(type(v)=="boolean",l) if CHECK[l]~=nil then return true,CHECK[l] end return false,v end,
 slider_float=function(l,v) return false,v end,slider_int=function(l,v) return false,v end,combo=function(l,v,t) if l=="##Weapon" then LABELS=t if PICK then return true,PICK end end return false,v end,drag_int=function(l,v) return false,v end,text=function(s) assert(type(s)=="string") end},{__index=function() return function() end end})
-- A language without texts, which notes what is looked up: run_tests.py compares that with the translations.
SEEN, LANGUAGE = {}, 12
package.loaded["re8_trainer.lang.zh_tw"] = setmetatable({}, { __index = function(_, text) SEEN[text] = true end })
package.path=SCRIPT:gsub("[^/]+$","").."?.lua;"..package.path
dofile(SCRIPT)
local T=0; os.clock=function() T=T+1 return T end
tick=function() cbs.on_pre_application_entry() end; frame=function() cbs.on_frame() end
PAGES={"Player","Combat","Abilities","Weapons","ESP and aimbot","Teleport","Items","World","Money and shop","Mercenaries","Hotkeys","Status"}
ui=function() cbs.on_draw_ui() for _,p in ipairs(PAGES) do NAV=p.."##nav" frame() end NAV=nil end
local function set(l,v) CHECK={[l]=v} ui() CHECK={} end
local function click(l) CLICK={[l]=true} ui() CLICK={} tick() end
local function tap(k) KEYS={[k]=true} frame() frame() KEYS={} frame() end
local function eq(a,b,w) if a~=b then error(w..": got "..tostring(a).." want "..tostring(b),2) end print("ok  "..w) end
tick() ui() eq(ERR,nil,"no player: no errors"); PL=true tick() ui()
local r=function(v) return function() return v end end
-- One hit, handled as createDamageRecord does it. Returns the damage the game used, or nil for no record.
RECORD=obj("record")
function hit(target,damage,after) local info=obj("info",{},{Damage=damage}) local args={0,target.addr,info.addr} st={}
 local skip,seen=hooks.createDamageRecord[1](args) if skip~="skip" then seen=info:get_field("Damage") if after then after() end end
 local ret=hooks.createDamageRecord[2](seen and RECORD.addr or 0) eq(info:get_field("Damage"),damage,"the hit keeps its own damage") eq(ret~=0,seen~=nil,"a record only for a hit that counts") return seen end
function ask(target,list) st={} hooks.checkEvaluationList[1]({0,target.addr,0,list}) return hooks.checkEvaluationList[2](1) end
for _,m in ipairs{"canDamage","calcDamage","canSubHealth","canDie"} do eq(hooks[m],nil,"the game never calls "..m) end
eq(ask(pd,2),1,"god off"); set("God mode",true)
eq(ask(pd,2),0,"god: no health lost or death"); eq(ask(pd,CANDAMAGE.addr),1,"god: hits still count"); eq(ask(ed,2),1,"enemy still damaged")
eq(hit(pd,10.0),10.0,"hits register unless ignored")
eq(hit(ed,10.0),10.0,"dmg normal"); set("One-hit kills",true)
eq(hit(ed,10.0),1000000.0,"one hit"); eq(hit(pd,10.0),10.0,"player dmg unscaled"); eq(hit(ed,0.0),0.0,"zero stays zero")
local exp=function() W.inc=W.inc-1 return 1 end
fire("expendBullet",{0,gun.addr},exp) eq(W.inc,6,"mag consumed off"); set("No reload",true)
eq(fire("expendBullet",{0,gun.addr},exp),1,"ret kept") eq(W.inc,6,"mag refunded"); eq(fire("get_isLoadNumInfinity",{0,gun.addr},r(0)),1,"inf flag")
local R1,R2="reduceItem(app.ItemCore.InstanceWork, System.Int32, System.Boolean)","reduceItem(System.UInt32, System.Int32, System.Boolean, System.Boolean)"
local n=function(a) return a[4] end
local hud=function(m) local a={0,0,7,10,40} fire(m,a,function() end) return a[3]..","..a[4]..","..a[5] end
eq(hud("updateInfo"),"7,10,40","counter: reserve as it is")
eq(fire(R1,{0,inv.addr,work.addr,3},n),3,"reduce off"); set("Unlimited items and reserve ammo",true)
eq(hud("updateInfo"),"7,10,4294967295","counter: infinite reserve") eq(hud("updateSubInfo"),"7,10,4294967295","counter: also of the second ammo")
eq(fire(R1,{0,inv.addr,work.addr,3},n),0,"reduce->0"); eq(fire(R1,{0,inv.addr,key.addr,1},n),1,"key item consumed")
eq(fire(R2,{0,inv.addr,55,2},n),0,"reduce by id->0"); FOUND=list{} eq(fire(R2,{0,inv.addr,55,2},n),2,"unknown id untouched")
SHOP=true eq(fire(R1,{0,inv.addr,work.addr,3},n),3,"shop untouched") SHOP=false
click("Heal") eq(HEAL,100.0,"heal"); click("Save position") click("Load position") eq(POS,"POS","pos") eq(WARP,true,"warp")
click("+1000##lei") eq(MONEY,1000,"lei") click("+10000##cp") eq(CP,10000,"cp")
tap(0x61) eq(saved.god_mode,false,"hotkey toggles once"); tap(0x65) tick() eq(ETS,0.0,"freeze") tap(0x65) tick() eq(ETS,1.0,"unfreeze")
saved.game_speed=0.5 saved.move_speed=2.0 tick() eq(TS,0.5,"slow") eq(SPEED,2.0,"fast") saved.game_speed=1.0 saved.move_speed=1.0 tick() eq(TS,1.0,"restored") eq(SPEED,1.0,"restored speed") TS=nil tick() eq(TS,nil,"time scale left alone at 1x")
CLICK={["Rebind##heal"]=true} ui() CLICK={} KEYS={[0x70]=true} frame() eq(saved.keys.heal,0x70,"rebind") KEYS={} frame()
ADD=nil tick() ui()
eq(table.concat(LABELS,"|"),"Axe|Item 00000010|Zed [Item 0000000A]|Zed [Item 0000000F]","weapon list filtered, sorted, labelled")
set("Show weapons from other modes",true) ui() eq(table.concat(LABELS,"|"),"Axe|Axe (Mercenaries)|Item 00000010|Zed [Item 0000000A]|Zed [Item 0000000F]","other modes shown on request, labelled")
set("Show weapons from other modes",false)
PICK=3 click("Add weapon") eq(STANDBY,true,"asks prefab to load") eq(ADD,nil,"not created while loading")
READY=true tick() eq(table.concat(ADD,","),"10,1,77,8","gun added with full magazine")
ADD=nil click("Add weapon") eq(ADD,nil,"duplicate refused")
HAVE=false PICK=1 click("Add weapon") eq(table.concat(ADD,","),"11,1,0,0","melee added without ammo")
HAVE=false READY=false ADD=nil click("Add weapon") for _=1,10 do tick() end READY=true tick() eq(ADD,nil,"gives up after timeout")

LV={0,0,2,1} local works={} for i=1,4 do works[i]=obj("lv",{get_customizedLevel=function() return LV[i] end,set_customizedLevel=function(n) LV[i]=n end}) end
local function units(n) local t={} for i=1,n do t[i]=obj("u") end return obj("cu",{get_units=list(t)}) end
PARTS={} plist=list(PARTS) plist.m.Add=function(p) PARTS[#PARTS+1]=p end plist.m.RemoveAt=function(i) table.remove(PARTS,i+1) end
sdk.create_instance=function(t) assert(t=="app.ItemCore.InstanceWork.CustomPartsWork") local p=obj("cpw") p.m.set_itemID=function(v) p.m.get_itemID=v end p.m.set_isActive=function(v) p.m.get_isActive=v end p.add_ref=function() return p end return p end
MADE=0 GW={inc=30} FULL=30
gwork=obj("gwork",{get_isHidden=false,get_itemID=10,get_stackSize=1,get_itemCategoryHash=778879675,get_customParameterWork=list(works),get_customPartsWork=plist,getMaxIncludeStackSize=function() return FULL end,
 get_includeStackSize=function() return GW.inc end,set_includeStackSize=function(n) GW.inc=n end})
gitem=obj("gitem",{get_work=gwork,onAttachment=function(p) ONATT=p end,makeCustomParameter=function() MADE=MADE+1 end,get_spec=obj("gs",{get_basic=obj("gb",{get_nameMessageID="LEMI"}),
 get_weapon=obj("gw",{get_IsGunSpec=true,get_performance=obj("gp",{get_customCostUnits=list{units(5),units(3),units(0),units(4)}})})})})
inv.m.get_items=list{gitem,obj("i",{get_work=work})} INV=true inv.m.findItemCore=function() return INV and gitem or nil end
tick() ui() ERR=nil
local lv=function() return table.concat(LV,",") end
click("+##gun1_0") eq(lv(),"1,0,2,1","power +1 only") eq(MADE,1,"stats rebuilt once")
click("-##gun1_1") eq(lv(),"1,0,2,1","cannot go below stock") eq(MADE,1,"no rebuild without a change")
click("Max all##gun1") eq(lv(),"5,3,2,4","max all, stat without upgrades untouched")
tick() ui() click("+##gun1_3") eq(LV[4],4,"cannot exceed max")
FULL=10 click("Stock##gun1") eq(lv(),"0,0,2,0","back to stock") eq(GW.inc,10,"magazine clamped to new capacity")
INV=false click("Max all##gun1") eq(lv(),"0,0,2,0","sold gun ignored") INV=true
-- the hammer: levels from the list of The Mercenaries, stats of its own, level 0 resets the value
do local specs2=S["app.ItemSpecification"].m local old,id,mk,full=specs2.findCustomSpec,gwork.m.get_itemID,gitem.m.makeCustomParameter,GW.inc
local param,labels={[0]=440,300},{} local text=imgui.text imgui.text=function(t) labels[t]=true return text(t) end
specs2.findCustomSpec=function(i) eq(i,118356972,"asked for the hammer") return obj("cs",{get_customCostUnits=list{units(5),units(3)},get_baseSpec_0=240,get_baseSpec_1=150}) end
gitem.m.set_parameter_0=function(v) param[0]=v end gitem.m.set_parameter_1=function(v) param[1]=v end gwork.m.get_itemID=118356972
gitem.m.makeCustomParameter=function() if LV[1]>0 then param[0]=240+40*LV[1] end if LV[2]>0 then param[1]=100+100*LV[2] end end
tick() ui() tick() ui() for k in pairs(labels) do labels[k]=nil end NAV="Mercenaries##nav" frame() for k in pairs(labels) do labels[k]=nil end frame() NAV=nil eq(labels["Electric charge rate"],true,"named as in the game") eq(labels["Rate of fire"],nil,"not like a gun")
do local seen,node,page={},imgui.tree_node,nil imgui.tree_node=function(l) seen[l]=(seen[l] or 0)+1 return node(l) end ui() imgui.tree_node=node eq(seen["LEMI##gun1"],1,"on one page only") end
click("Max all##gun1") eq(lv(),"5,3,2,0","all levels") eq(param[0],440,"power applied") tick() ui()
click("-##gun1_0") eq(param[0],400,"one less") eq(param[1],400,"the other kept") tick() ui() click("Stock##gun1") eq(lv(),"0,0,2,0","stock") eq(param[0],240,"power reset") eq(param[1],150,"and charge rate")
imgui.text=text specs2.findCustomSpec,gwork.m.get_itemID,gitem.m.makeCustomParameter=old,id,mk tick() ui() tick() ui() end
do local find=inv.m.findItems HIDDEN=nil SIGHT=nil
local sight=obj("sight",{get_work=obj("sw",{set_isHidden=function(v) HIDDEN=v end,get_isHidden=function() return HIDDEN end})})
inv.m.findItems=function(id) if id==30 then return list{SIGHT} end return find(id) end
S["app.InventoryManager"].m.createAndAddItem=function(id) ADDS=(ADDS or 0)+1 if not FULLINV then SIGHT=sight end end
local before=MADE READY=true FULLINV=true click("Attach Sight##gun1") for _=1,10 do tick() end eq(#PARTS,0,"full inventory attaches nothing") eq(ADDS,1,"part added only once")
FULLINV=false click("Attach Other gun##gun1") click("Attach No prefab##gun1") tick() eq(ADDS,1,"parts for other guns not offered")
click("Attach Sight##gun1") tick() tick() eq(#PARTS,1,"part registered on the gun") eq(PARTS[1].m.get_itemID,30,"right part") eq(PARTS[1].m.get_isActive,true,"part active")
eq(HIDDEN,true,"part item hidden") eq(ONATT,sight,"gun told about the part") eq(MADE,before+1,"stats rebuilt")
click("Attach Sight##gun1") tick() eq(#PARTS,1,"not attached twice") tick() ui()
inv.m.removeItem=function(w,destroy) assert(destroy==true) GONE=w SIGHT=nil end
gitem.m.get_specialAttachmentItemId=30 gitem.m.get_isAttachmentSpecialItem=true click("Remove Sight##gun1") eq(#PARTS,1,"special part not removed")
gitem.m.get_isAttachmentSpecialItem=false before=MADE GW.inc=30 FULL=10 click("Remove Sight##gun1")
eq(#PARTS,0,"part taken off") eq(MADE,before+1,"stats rebuilt after removal") eq(GW.inc,10,"magazine clamped after removal") eq(GONE,sight.m.get_work,"hidden part item removed")
tick() ui() click("Attach Sight##gun1") tick() tick() eq(#PARTS,1,"can be attached again") inv.m.findItems=find end
local G={RecoilXAngle=2.0,RecoilYAngle=3.0,Radius=0.5,DiffusionRadius=0.25}
local gs=obj("gunspec",{},G) gun.m.get_spec=obj("sp",{get_weapon=obj("wp",{get_gun=gs})})
local pg=obj("pg",{get_weaponGun=gun}) local cur=function() return G.RecoilXAngle..","..G.RecoilYAngle..","..G.Radius..","..G.DiffusionRadius end
local seen local shot=function() seen=cur() return 0 end
eq(SHOOTS,6,"all six player gun classes hooked")
fire("shoot",{0,pg.addr},shot) eq(seen,"2.0,3.0,0.5,0.25","shot unchanged when off")
set("No recoil",true) fire("shoot",{0,pg.addr},shot) eq(seen,"0.0,0.0,0.5,0.25","recoil removed during shot") eq(cur(),"2.0,3.0,0.5,0.25","recoil restored after")
set("No recoil",false) set("No spread",true) fire("shoot",{0,pg.addr},shot) eq(seen,"2.0,3.0,0.0,0.0001","spread removed during shot") eq(cur(),"2.0,3.0,0.5,0.25","spread restored after")
set("No spread",false)
-- Crosshair: the shared weapon spec only holds the picked type while the crosshair is set up.
do local R={ReticleTypeHash=3963529169} local sp=obj("isp",{get_weapon=obj("wsp",{},R)}) local C={WeaponID=5}
 local during local function setup() return fire("setupTypePanel",{0,0,sp.addr},function() during=R.ReticleTypeHash return 0 end) end
 local combo=imgui.combo local function pick(i) imgui.combo=function(l,v,t) if l=="##Crosshair" then eq(#t,12,"default, 10 crosshairs and custom") return true,i end return combo(l,v,t) end ui() imgui.combo=combo end
 local asked,open=nil,true local order=obj("ro",{setWeaponID=function(id) asked=id end})
 cont.m.get_playerReticleController=obj("rc",{reticleHandleOrder=function() return open and order or nil end},C)
 setup() eq(during,3963529169,"crosshair unchanged by default") tick() eq(C.WeaponID,5,"crosshair not reopened by default")
 pick(5) eq(saved.crosshair,5,"crosshair saved") tick() eq(C.WeaponID,0,"crosshair set up again after a change") eq(asked,5,"a hidden crosshair too") asked=nil
 C.WeaponID=5 tick() eq(C.WeaponID,5,"only once") eq(asked,nil,"asked only once") open=false
 setup() eq(during,2384002380,"picked crosshair during setup") eq(R.ReticleTypeHash,3963529169,"spec restored after")
 R.ReticleTypeHash=0 setup() eq(during,0,"weapon without a crosshair left alone") R.ReticleTypeHash=4204964231 setup() eq(during,4204964231,"mine sign left alone") R.ReticleTypeHash=3963529169
 eq(fire("setupTypePanel",{0,0,0},function() return 7 end),7,"no spec: no error")
 pick(1) tick() eq(C.WeaponID,0,"set up again for the default") eq(asked,nil,"no crosshair: nothing to ask") setup() eq(during,3963529169,"default is back")
 Vector3f={new=function(x,y,z) return {x=x,y=y,z=z} end} Vector4f={new=function(x,y,z,w) return {x=x,y=y,z=z,w=w} end}
 -- Look and size. This type is twice as wide when not aiming.
 local did,size={},nil local names={"setHolding","setRoughHolding","setFiring"}
 local ret=obj("ret",{}) for _,m in ipairs(names) do ret.m[m]=function(id) if hooks[m][1]({0,ret.addr,id})~="skip" then did[#did+1]=m..id end end end
 local function play() did={} for _,m in ipairs(names) do ret:call(m,77) end return table.concat(did," ") end
 local normal="setHolding77 setRoughHolding77 setFiring77"
 local color local panel=obj("panel",{set_Scale=function(v) size=v.x end,set_ColorScale=function(v) color=v.x..","..v.y..","..v.z..","..v.w end}) order.m.get_driver=obj("driver",{get_typeMainPanel=panel}) open=true
 eq(play(),normal,"looks unchanged by default") set("No spread",true) eq(play(),normal,"no spread leaves the crosshair alone") set("No spread",false)
 tick() eq(size,nil,"size untouched by default")
 C.WeaponID=5 click("Always aiming##crosshair_look") eq(C.WeaponID,0,"look applied at once") eq(play(),"setHolding77 setHolding77 setHolding77","always aiming")
 click("Always not aiming##crosshair_look") eq(play(),"setRoughHolding77 setRoughHolding77 setRoughHolding77","always not aiming")
 click("Game default##crosshair_look") eq(play(),normal,"look back to default")
 local function sized(m) ret:call(m,77) tick() return size end
 local slider=imgui.slider_float local function slide(n) imgui.slider_float=function(l,v,...) if l=="##Size" or l=="##crosshair_size" then return true,n end return slider(l,v,...) end ui() imgui.slider_float=slider eq(saved.crosshair_size,n,"size saved") end
 set("Fixed size",true) eq(sized("setHolding"),1.0,"0 is the aiming size") eq(sized("setRoughHolding"),0.5,"and as narrow when not aiming")
 did={} ret:call("setFiring",77) eq(did[1],"setRoughHolding77","no kick when firing")
 slide(1.0) eq(sized("setRoughHolding"),1.0,"1 is the widest") eq(sized("setHolding"),2.0,"and as wide when aiming")
 R.ReticleTypeHash=4204964231 setup() eq(sized("setHolding"),1.0,"mine sign not resized") R.ReticleTypeHash=3963529169 setup() eq(sized("setHolding"),2.0,"resized again")
 set("Fixed size",false) eq(sized("setHolding"),1.0,"size back to normal") eq(color,"1.0,1.0,1.0,1.0","color untouched by the size")
 -- Color
 sdk.create_managed_string=function(s) local o=obj(s) o.add_ref=function() return o end return o end
 local option=function() local v=hooks.getStringValue[2](7) return v==7 and 7 or ptr[v]._n end
 eq(option(),7,"game's own color by default") C.WeaponID=5 set("Custom color",true) tick() eq(C.WeaponID,0,"color applied at once")
 eq(option(),"DEFAULT","tinted from white") eq(color,"0.0,1.0,1.0,1.0","custom color")
 imgui.color_edit3=function() return true,{x=0.5,y=0.25,z=0.75} end ui() imgui.color_edit3=nil tick() eq(color,"0.5,0.25,0.75,1.0","picked color") eq(saved.crosshair_b,0.75,"color saved")
 set("Custom color",false) set("Rave mode",true) tick() local one=color tick() eq(one~=color,true,"rave changes every frame") eq(option(),"DEFAULT","rave tints from white too")
 R.ReticleTypeHash=4204964231 setup() tick() eq(color,"1.0,1.0,1.0,1.0","mine sign keeps its color") R.ReticleTypeHash=3963529169 setup()
 C.WeaponID=5 set("Rave mode",false) tick() eq(color,"1.0,1.0,1.0,1.0","color back to normal") eq(option(),7,"and the game's option") eq(C.WeaponID,0,"game's color shown again")
 -- Width and height
 local high panel.m.set_Scale=function(v) size,high=v.x,v.y end
 local function drag(key,n) imgui.slider_float=function(l,v,...) if l=="##"..key then return true,n end return slider(l,v,...) end ui() imgui.slider_float=slider end
 drag("crosshair_width",2.0) tick() eq(size,2.0,"stretched sideways") eq(high,1.0,"but not upwards") drag("crosshair_width",1.0) tick() eq(size,1.0,"width back to normal")
 -- Custom, drawn by the trainer
 local shown={} local old=draw draw=setmetatable({},{__index=function(_,n) return function(...) shown[#shown+1]={n,...} end end})
 local function drawn(n) shown={} frame() local k=0 for _,s in ipairs(shown) do if s[1]==n then k=k+1 end end return k end
 local on,limited=true,false order.m.get_driver.m.get_status=obj("status",{get_isEnabled=function() return on end,get_isRestrainDraw=function() return limited end})
 C.ReticleState="Hold" ui() eq(drawn("filled_rect"),0,"nothing drawn for the game's own")
 pick(12) ret:call("setHolding",77) tick() eq(color,"1.0,1.0,1.0,0.0","game's crosshair hidden") ui() eq(drawn("filled_rect"),8,"four lines with outlines")
 eq(shown[5][1]=="filled_rect" and shown[5][2]==960-6-12 and shown[5][4]==12 and shown[5][5]==2,true,"line next to the gap") eq(shown[5][6],0xFFFFFFFF,"white by default")
 ret:call("setRoughHolding",77) tick() drawn("x") eq(shown[5][2],960-6-12-14,"wider when not aiming") ret:call("setHolding",77) tick()
 set("No top line",true) eq(drawn("filled_rect"),6,"top line left out") set("No top line",false)
 drag("crosshair_dot",4.0) eq(drawn("filled_circle"),2,"dot") drag("crosshair_dot",0.0) eq(drawn("filled_circle"),0,"no dot")
 drag("crosshair_circle",20.0) eq(drawn("outline_circle")>0,true,"circle") drag("crosshair_circle",0.0)
 set("Custom color",true) drawn("x") eq(shown[5][6],0xFFBF4080,"custom color drawn") set("Custom color",false)
 for _,why in ipairs{"Hide","NoHold"} do C.ReticleState=why tick() eq(drawn("filled_rect"),0,"not drawn in state "..why) end C.ReticleState="Hold"
 on=false tick() eq(drawn("filled_rect"),0,"not drawn when the game hides it") on=true limited=true tick() eq(drawn("filled_rect"),0,"nor in menus") limited=false
 R.ReticleTypeHash=2438217788 setup() tick() eq(drawn("filled_rect"),0,"charge ring kept") eq(color,"1.0,1.0,1.0,1.0","and shown") R.ReticleTypeHash=3963529169 setup()
 on=false tick() NAV="Combat##nav" frame() NAV=nil eq(drawn("filled_rect"),8,"preview while editing") on=true
 pick(1) tick() eq(color,"1.0,1.0,1.0,1.0","game's crosshair back") eq(drawn("filled_rect"),0,"custom gone") draw=old
 eq(ERR,nil,"no crosshair errors") open=false end
gun.m.get_isPlayerEquip=false set("No reload",true) eq(fire("get_isLoadNumInfinity",{0,gun.addr},r(0)),0,"other people's guns not infinite")
gun.m.get_isPlayerEquip=true eq(fire("get_isLoadNumInfinity",{0,gun.addr},r(0)),1,"player's gun infinite")
do local flow=obj("flow",{get_isExecute=function() return SAVING end,requestSlotSaveData=function() if FAIL then error("boom") end SAVING=true end}) S["app.SaveLoadFlowManager"]=flow SAVING=false PAUSE=false
click("Open typewriter (save)") eq(SAVING,true,"save menu requested") eq(PAUSE,true,"game paused for the save menu") tick() eq(PAUSE,true,"stays paused while it is open")
SAVING=false tick() eq(PAUSE,false,"unpaused after saving")
FAIL=true click("Open typewriter (save)") eq(PAUSE,false,"unpaused when opening fails") assert(ERR:find("boom")) ERR=nil FAIL=false
local op,valid=0,true local HIDES=0 local res=obj("res",{get_operation=function() return op end},{contentsID=0}) res.add_ref=function() return res end
local mk=sdk.create_instance sdk.create_instance=function(t) return t=="app.GUIShop.OperationResult" and res or mk(t) end
local h=obj("h",{isValid=function() return valid end,get_driver=obj("drv",{get_order=obj("ord",{openShop=function(m,c,e,r) SHOPARGS=table.concat({m,c,tostring(e)},",") assert(r==res) end,hide=function(i,u,d,l) assert(i==false and u==true and d==true and l=="") HIDES=HIDES+1 op=2238269272 end})})}) h.add_ref=function() return h end
S["app.GUIManager"]=obj("gm",{createGUI=function(id) GUI=id return h end}) S["app.ShopAssortmentManager"]=obj("sam",{get_shopAssortment=0,activateShop=function(id) ASSORT=id end})
click("Open the Duke's shop") eq(GUI,4030750821,"shop GUI created") eq(SHOPARGS,"Menu,0,true","shop opened on its menu") eq(res:get_field("contentsID"),2315527539,"result starts as in the game") eq(ASSORT,3294197828,"default stock when none is active") eq(PAUSE,true,"paused in shop")
set("Unlimited items and reserve ammo",true) eq(fire(R1,{0,inv.addr,work.addr,3},n),3,"selling really removes the item")
GUI=nil click("Open the Duke's shop") eq(GUI,nil,"not opened twice") op=2238269272 tick() eq(PAUSE,false,"unpaused after the shop") eq(HIDES,1,"hidden like the game does")
eq(fire(R1,{0,inv.addr,work.addr,3},n),0,"unlimited items back after the shop")
op=0 click("Open the Duke's shop") valid=false tick() eq(PAUSE,false,"unpaused if the shop disappears") eq(HIDES,1,"nothing to hide then")
op=0 valid=true click("Open the Duke's shop") eq(PAUSE,true,"open again") HIDES=0 click("Close the Duke's shop") tick() eq(HIDES>0,true,"closed from the menu") eq(PAUSE,false,"unpaused after closing it")
PAUSE=true GUI=nil click("Open the Duke's shop") eq(GUI,nil,"not opened over another menu") PAUSE=false
local knife,right=obj("knife"),gitem gitem.m.get_isPlayerEquip=true GONE=nil
cont.m.get_equipController=obj("eq",{get_equipWeaponRight=function() return right end})
click("Discard##item1") eq(GONE,nil,"gun in hand not discarded") right=knife click("Discard##item1") eq(GONE,gwork,"item discarded") end
do UPS=0 click("Unlock##Max health 1") eq(BOOST[3522779904],true,"health boost unlocked") eq(UPS,1,"boost applied once")
BOOST[4216644824]=true click("Unlock##Move speed") eq(UPS,1,"owned boost not applied again")
NOBOOST=true click("Unlock##Guard strength 1") eq(BOOST[1003293312],nil,"unsupported boost reported, not faked") NOBOOST=false
local im=S["app.InventoryManager"].m local add,hook_runs=im.createAndAddItem,false
im.createAndAddItem=function(id) assert(id==269218988) if FULLINV then return end BAGS=BAGS+1 if hook_runs then LEVEL=LEVEL+1 end end
FULLINV=false BAGS,LEVEL=0,1 READY=false STANDBY=nil click("Add inventory space") eq(BAGS,0,"waits for the bag prefab") eq(STANDBY,true,"bag prefab requested")
READY=true tick() eq(BAGS,1,"bag added") eq(LEVEL,2,"case grown")
hook_runs=true click("Add inventory space") eq(LEVEL,3,"not grown twice when the game already did it")
FULLINV=true click("Add inventory space") eq(LEVEL,3,"no growth without the bag") FULLINV=false
click("Add inventory space") eq(BAGS,3,"third bag") im.createAndAddItem=add end
do local note,buttons="The game has no upgrades or attachments for this gun.",{}
local perf=gitem.m.get_spec.m.get_weapon.m.get_performance local units,work_id=perf.m.get_customCostUnits,gwork.m.get_itemID
local text,button=imgui.text,imgui.button
imgui.text=function(t) text(t) if t==note then NOTE=true end end imgui.button=function(l) buttons[l]=true return button(l) end
perf.m.get_customCostUnits=obj("none",{get_Count=0}) gwork.m.get_itemID=987654 NOTE=nil local gun_type=gitem.get_type_definition gitem.get_type_definition=function() return {is_a=function(_,t) return t=="app.WeaponGunCore" end} end tick() ui() tick() buttons={} ui()
eq(NOTE,true,"gun without upgrades listed with a note")
local real_gun=gitem.get_type_definition gitem.get_type_definition=function() return {is_a=function() return false end} end
NOTE=nil tick() ui() tick() NOTE=nil ui() eq(NOTE,nil,"materials not listed as guns") gitem.get_type_definition=real_gun tick() ui() tick() buttons={} ui()
 eq(buttons["Max all##gun1"],nil,"no upgrade buttons on it")
perf.m.get_customCostUnits=units gwork.m.get_itemID=work_id imgui.text,imgui.button=text,button gitem.get_type_definition=gun_type end
do local herb,med=501,502
S["app.ItemSpecification"].m.getItemCompoundList=list{}
local function count(id,have) return fire("getTotalStackSize",{0,inv.addr,id,1,0},function() return have end) end
local function crafting(fn) local v fire("compoundImplement",{0,0},function() v=fn() end) return v end
local function use() return fire(R2,{0,inv.addr,herb,2,1,0},function(x) return x[4] end) end
set("Unlimited items and reserve ammo",false) set("Craft without materials",true)
eq(crafting(function() return count(herb,0) end),0,"nothing faked before recipes load") assert(ERR:find("no crafting materials")) ERR=nil
S["app.ItemSpecification"].m.getItemCompoundList=list{obj("data",{get_units=list{obj("recipe",{get_materialUnits=list{obj("mat",{get_itemID=herb})}})}})}
set("Craft without materials",false)
eq(crafting(function() return count(herb,0) end),0,"real material count when off") eq(crafting(use),2,"materials used when off")
set("Craft without materials",true)
eq(crafting(function() return count(herb,0) end),99,"materials always in stock while crafting")
eq(crafting(function() return count(herb,150) end),150,"larger real stock kept")
eq(crafting(function() return count(med,3) end),3,"other items counted honestly in the craft menu")
eq(crafting(use),0,"materials not used up")
eq(crafting(function() return crafting(function() return 1 end) and count(herb,0) end),99,"nested menu calls keep it on")
eq(count(herb,0),0,"real count outside the craft menu") eq(use(),2,"materials used normally elsewhere") set("Craft without materials",false) end
do local own,calls={[602]=true},0
S["app.FileManager"]=obj("fm",{hasRecipe=function(id) return own[id]==true end,addRecipe=function(id) calls=calls+1 own[id]=true end})
local function recipe(key,id) return obj("r",{get_keyItemID=key,get_itemID=id}) end
S["app.ItemSpecification"].m.getItemCompoundList=list{obj("a",{get_units=list{recipe(601,1),recipe(602,1),recipe(0,1)}}),obj("b",{get_units=list{recipe(603,1),recipe(604,14),recipe(2180083513,1)}})}
click("Add all crafting recipes") eq(own[601],true,"recipe added") eq(own[603],true,"recipe from second file added") eq(calls,2,"owned and always-known recipes left alone")
eq(own[604],nil,"recipe whose item does not exist skipped") click("Add all crafting recipes") eq(calls,2,"nothing added twice") end
do local im,specs=S["app.InventoryManager"].m,S["app.ItemSpecification"].m
local add,total,find,room=im.createAndAddItem,inv.m.getTotalStackSize,specs.findPrefab,99 local have,sizes=0,{}
inv.m.getTotalStackSize=function() return have end
specs.findItemSpec=obj("spec",{get_basic=obj("basic",{get_maxStackSize=4})})
im.createAndAddItem=function(id,n) sizes[#sizes+1]=n have=math.min(have+n,room) end
READY=false click("Add to inventory") eq(#sizes,0,"item waits for its prefab") READY=true tick()
eq(table.concat(sizes,","),"4,4,2","item added in full stacks") eq(have,10,"whole amount added")
room=15 click("Add to inventory") eq(have,15,"stops when the inventory is full")
specs.findPrefab=function() end sizes={} click("Add to inventory") eq(#sizes,0,"item missing in this mode not added")
specs.findPrefab=find sizes={} have=0 local w={} local mk=sdk.create_instance
sdk.create_instance=function(t) local o=obj("w",{set_itemID=function(v) w.id=v end,set_stackSize=function(v) w.n=v end,set_isHidden=function(v) w.hidden=v end}) o.add_ref=function() return o end return o end
specs.findItemSpec.m.categoryOf=obj("cat",{get_hash=7}) specs.findItemSpec.m.isHidable=function(c) return c==7 end
inv.m.addItem=function(_,safe,slot,merge) assert(w.hidden and safe==false and slot==true and merge==true) have=have+w.n end
click("Add to inventory") eq(have,10,"material added without a free slot") eq(#sizes,0,"slot-checking call not used for materials")
sdk.create_instance=mk specs.findItemSpec=nil im.createAndAddItem,inv.m.getTotalStackSize=add,total
local id,hidden=gwork.m.get_itemID,gwork.m.get_isHidden local seen,text,button=0,imgui.text,imgui.button
imgui.button=function(l) if l:find("^Discard##item") then seen=seen+1 end return button(l) end
local function shown(i,h) gwork.m.get_itemID,gwork.m.get_isHidden=i,h tick() ui() tick() seen=0 ui() return seen end
local visible=shown(id,false) eq(shown(1166469749,true),visible,"hidden materials listed in stacks") eq(shown(987654,true),visible-1,"other hidden items not listed")
gwork.m.get_itemID,gwork.m.get_isHidden,imgui.button=id,hidden,button tick() ui() end
do -- ESP and aimbot, with a camera that turns the way the game's lateUpdate does
Vector3f={new=function(x,y,z) return {x=x,y=y,z=z} end} local V=Vector3f.new
local yaw,pitch,aiming=0,0,true local cam_pos=V(0,1.6,0)
local extra={AdditionalHorizontalRotation=0.0,AdditionalVerticalRotation=0.0}
local pcam=obj("pcam",{get_isGunAim=function() return aiming end},extra) cont.m.get_playerCamera=pcam
local function late() yaw=yaw+extra.AdditionalHorizontalRotation pitch=math.max(-70,math.min(70,pitch-extra.AdditionalVerticalRotation))
 extra.AdditionalHorizontalRotation=0.0 extra.AdditionalVerticalRotation=0.0 end
local function forward() local y,p=math.rad(yaw),math.rad(pitch) return V(-math.sin(y)*math.cos(p),math.sin(p),-math.cos(y)*math.cos(p)) end
sdk.get_primary_camera=function() return obj("camera",{get_FOV=60.0,get_WorldMatrix=function() local f=forward() return {[2]=V(-f.x,-f.y,-f.z),[3]=cam_pos} end}) end
local WALL=nil sdk.create_instance=function(t) assert(t:find("^via.physics.CastRay"),t) local function hits() if FILTER=="DamageCheckDefault" then return HURT or {} end return WALL or {} end local o=obj(t,{set_FilterInfo=function(f) FILTER=f end,get_NumContactPoints=function() return #hits() end,getContactPoint=function() return obj("point",{},{Position=V(-1,1.7,-10)}) end,getContactCollidable=function(i) local h=hits()[i+1] return obj("col",{get_GameObject=function() if type(h)=="string" then error(h,0) end return h end}) end}) o.add_ref=function() return o end return o end
local find=sdk.find_type_definition sdk.find_type_definition=function(t) local d=find(t) if not t:find("Cast") and t~="via.physics.System" then return d end
 return {get_method=function(_,m) return {call=function(_,_,q,r) if m:find("^castRay") then RAYS=(RAYS or 0)+1 assert(q._n=="via.physics.CastRayQuery" and r._n=="via.physics.CastRayResult") end return "filter" end} end} end
local function enemy(x,z,joints,name) local e={dead=false,x=x,z=z} local tr
 local function joint(n,y) return obj("j",{get_Name=n,get_Position=function() return V(e.x,y,e.z) end}) end
 local js=joints and {joint("Root",0),joint("Spine_1",1.0),joint("Head",1.7)}
 tr=obj("tr",{get_Position=function() return V(e.x,0,e.z) end,get_Joints=js and {get_elements=function() return js end} or nil}) tr.m.get_Root=tr
 e.go=obj("ego",{get_Transform=tr,get_Name=name or "em1240_00",get_Valid=true,set_TimeScale=function() end})
 e.dc=obj("dc",{get_isDead=function() return e.dead end,get_health=25.0,get_maxHealth=100.0})
 e.conf=obj("conf",{get_GameObject=e.go,getReferenceContainer=obj("new empty rc"),get_references=obj("rc",{get_damageController=e.dc})}) return e end
local near,far=enemy(-1,-10,true),enemy(3,-10,true,"em9999_01")
S["app.EnemyManager"].m["getActiveEnemy()"]=list{near.conf,far.conf}
local shapes={} draw=setmetatable({world_to_screen=function(p) if p.z<0 then return {x=500+p.x*10,y=500-p.y*100} end end},{__index=function(_,n) return function(...) shapes[#shapes+1]={n,...} end end})
imgui.get_display_size=function() return {x=1000,y=800} end
local function count(n) local c=0 for _,s in ipairs(shapes) do if s[1]==n then c=c+1 end end return c end
local function step() tick() late() cbs.on_application_entry() shapes={} frame() end
local function off(e,y) local f,d=forward(),V(e.x-cam_pos.x,y-cam_pos.y,e.z-cam_pos.z) local l=math.sqrt(d.x^2+d.y^2+d.z^2) return math.deg(math.acos(math.min(1,(f.x*d.x+f.y*d.y+f.z*d.z)/l))) end
local seen_text,text={},imgui.text imgui.text=function(s) seen_text[s]=true end
step() eq(#shapes,0,"nothing drawn when off") eq(yaw,0,"camera untouched when off")
set("ESP",true) step() eq(count("outline_rect"),2,"both enemies boxed") eq(shapes[1][6],0xFF40FF40,"visible colour") eq(yaw,0,"ESP does not aim")
do local labels={} for _,s in ipairs(shapes) do if s[1]=="text" then labels[#labels+1]=s[2]:match("^%S+") end end eq(table.concat(labels,","),"Lycan,em9999_01","known enemies named, others keep their code") end
 ui() eq(seen_text["Enemies: 2 active, 2 tracked"],true,"enemy count shown") imgui.text=text
local wall=obj("wall",{get_Valid=true,get_Transform=obj("wt",{})}) local held=obj("held",{get_Valid=true,get_Transform=obj("ht",{get_Root=near.go.m.get_Transform})}) local mine=obj("mine",{get_Transform=obj("mt",{get_Root=tr})})
local function colour() step() step() return shapes[1][6] end
WALL={wall} eq(colour(),0xFF4060FF,"hidden colour") WALL={held,wall} eq(colour(),0xFF40FF40,"enemy hit before the wall") WALL={go,mine,wall} eq(colour(),0xFF4060FF,"player and own gun ignored") WALL={go} eq(colour(),0xFF40FF40,"nothing but the player in the way") WALL=nil step()
RAYS=0 cbs.on_application_entry() eq(RAYS,0,"no rays while rendering")
near.dead=true step() eq(count("outline_rect"),1,"dead enemy dropped at once") near.dead=false
saved.esp_distance=5.0 step() eq(count("outline_rect"),0,"range limit") saved.esp_distance=60.0
near.z=10 step() eq(count("outline_rect"),1,"enemy behind the camera not drawn") near.z=-10
saved.aim_smooth=0.0 set("Aimbot",true) aiming=false step() eq(yaw,0,"no aim while the gun is down") eq(count("outline_circle"),1,"area shown")
aiming=true step() eq(off(near,1.7)<0.01,true,"snaps to the head of the closest enemy") eq(yaw>0,true,"left is positive yaw")
for _,start in ipairs{8,-8} do yaw,pitch=0,start saved.aim_smooth=2.0 for _=1,60 do step() end eq(off(near,1.7)<0.05,true,"settles on the head from "..(start>0 and "above" or "below")) end saved.aim_smooth=0.0
near.x=-1.5 far.x=-1.2 step() eq(off(near,1.7)<0.01,true,"stays on its target when another gets closer")
near.dead=true step() eq(off(far,1.7)<0.01,true,"moves on after a kill") near.dead=false
saved.aim_point=2 step() eq(off(far,1.0)<0.01,true,"body") saved.aim_point=1
yaw,pitch=0,0 WALL={wall} step() step() eq(yaw,0,"no aim through walls") set("Only visible",false) step() eq(yaw~=0,true,"through walls when allowed") set("Only visible",true) WALL=nil
yaw,pitch=120,0 step() eq(yaw,120,"enemy outside the area ignored")
yaw,pitch=0,0 step() yaw,pitch=0,0 tick() tick() tick() late() eq(off(near,1.7)<0.01 or off(far,1.7)<0.01,true,"no build-up while paused")
near.x,near.z=-1,10 far.dead=true yaw,pitch=-175,0 step() eq(off(near,1.7)<0.01,true,"takes the short way round") near.z=-10
saved.aim_smooth=10.0 yaw,pitch=0,0 local before=off(near,1.7) step() local after=off(near,1.7) eq(after<before and after>0.5,true,"smoothing turns part of the way") for _=1,60 do step() end eq(off(near,1.7)<0.05,true,"and gets there")
status.m.get_isEventActionActive=true yaw,pitch=0,0 step() eq(yaw,0,"no aim during events") eq(#shapes,0,"nothing drawn during events") status.m.get_isEventActionActive=nil
local kind={Value=0} extra.BaseTransSolver=obj("solver",{},{["<currentType>k__BackingField"]=obj("kind",{},kind)}) step() eq(#shapes>0,true,"drawn while the player moves the camera")
kind.Value=6 step() eq(#shapes,0,"nothing drawn while the game moves the camera") extra.RideVehicleObject=obj("boat") step() eq(#shapes>0,true,"still drawn in vehicles") extra.RideVehicleObject=nil for value,what in pairs({[2]="when hit",[9]="in a quick turn",[12]="at a ballista",[14]="through a rifle scope"}) do kind.Value=value step() eq(#shapes>0,true,"drawn "..what) end
for _,value in ipairs({7,10,11,15}) do kind.Value=value step() eq(#shapes,0,"nothing drawn with camera "..value) end
kind.Value=0 S["app.MovieManagerApp"]=obj("movies",{get_IsPlayingFullScreenMovie=true}) step() eq(#shapes,0,"nothing drawn over a movie") S["app.MovieManagerApp"]=nil step() eq(#shapes>0,true,"back after the cutscene") kind.Value=nil step() eq(#shapes>0,true,"drawn in third person")
do -- triggerbot
local real=os.clock local now=real() os.clock=function() return now end
local function asks(id) return fire("isRequested",{0,0,id,false},function() return 0 end) end
local function frame_(dt) now=now+(dt or 0.3) tick() return asks("AttackRightTrigger")~=0 and asks("AttackRightDown")~=0 end
local toint=sdk.to_int64 local ids={AttackRightTrigger=11,AttackRightDown=12,Reload=13}
sdk.to_int64=function(x) return ids[x] or toint(x) end local fd=sdk.find_type_definition
sdk.find_type_definition=function(t) local d=fd(t) if t~="app.Input.PlayerInputID" then return d end return {get_field=function(_,f) return {get_data=function() return ids[f] end} end} end
local loaded,auto=true,false local rifle=obj("rifle",{get_isShootable=function() return loaded end,get_isLoadNumInfinity=false,enableFullAuto=function() return auto end})
local equip=cont.m.get_equipController cont.m.get_equipController=obj("eq",{get_equipWeaponRight=rifle})
near.dead,far.dead=false,false set("Aimbot",false) HURT={near.go} eq(frame_(),false,"no firing when off")
set("Triggerbot",true) HURT=nil eq(frame_(),false,"no firing at nothing") HURT={wall} eq(frame_(),false,"no firing at other objects")
HURT={near.go} eq(frame_(),true,"fires at an enemy") eq(asks("Reload"),0,"only the fire button")
eq(frame_(0.06),false,"semi-automatic: released again") eq(frame_(0.06),true,"and pressed again")
auto=true frame_() eq(frame_(0.06) and frame_(0.06) and frame_(0.06),true,"automatic: held") auto=false
WALL={wall} eq(frame_(),false,"not through walls") WALL=nil
HURT={go,mine,held} eq(frame_(),true,"own body ignored, body parts count") HURT={near.go}
near.dead=true eq(frame_(),false,"not at the dead") near.dead=false tick()
aiming=false eq(frame_(),false,"not while the gun is down")
set("Also without aiming",true) eq(frame_(),true,"from the hip when allowed") rifle.m.get_isShootable=nil eq(frame_(),false,"never swings the knife") rifle.m.get_isShootable=function() return loaded end
loaded=false eq(frame_(),false,"not from the hip with an empty gun") loaded=true set("Also without aiming",false) aiming=true
do local smooth=saved.aim_smooth saved.aim_smooth=0.0 local crow=enemy(-1,-10,true,"em3000_00") S["app.EnemyManager"].m["getActiveEnemy()"]=list{crow.conf} HURT={crow.go} tick()
eq(frame_(),false,"triggerbot leaves animals alone") set("Aimbot",true) yaw,pitch=0,0 step() eq(yaw,0,"so does the aimbot") step() eq(count("outline_rect"),1,"animal shown")
set("Show animals",false) step() eq(count("outline_rect"),0,"animal hidden") set("Show animals",true)
set("Target animals",true) step() eq(yaw~=0,true,"aimbot goes for animals when allowed") set("Aimbot",false) eq(frame_() or frame_(),true,"so does the triggerbot") set("Target animals",false) yaw,pitch=0,0
local puncher=enemy(-1,-10,true,"em3081_00") S["app.EnemyManager"].m["getActiveEnemy()"]=list{puncher.conf} HURT={puncher.go} tick() eq(frame_() or frame_(),true,"em3081 fights back, so it is a target")
local duke=enemy(-1,-10,true,"em4070_00") S["app.EnemyManager"].m["getActiveEnemy()"]=list{duke.conf} HURT={duke.go} set("Target animals",true) set("Aimbot",true) frame_() yaw,pitch=0,0 step() step()
eq(count("outline_rect"),0,"the Duke is not shown") eq(yaw,0,"nor aimed at") set("Aimbot",false) eq(frame_() or frame_(),false,"nor shot at") set("Target animals",false) yaw,pitch=0,0
S["app.EnemyManager"].m["getActiveEnemy()"]=list{near.conf,far.conf} HURT={near.go} tick() tick() saved.aim_smooth=smooth end
do local smooth=saved.aim_smooth saved.aim_smooth=0.0 yaw,pitch=0,0 set("Aimbot",true) -- silent aim, also with the triggerbot
local oldvt,toptr,toobj=sdk.to_valuetype,sdk.to_ptr,sdk.to_managed_object local mine_=true local shotgun=obj("shotgun",{get_isPlayerEquip=function() return mine_ end})
sdk.to_ptr=function(v) return v end sdk.to_managed_object=function(v) if v==shotgun then return v end return toobj(v) end
local function floats(t) return {t=t,read_float=function(s,a) return s.t[a] end,write_float=function(s,a,v) s.t[a]=v end,address=function(s) return s end} end
sdk.to_valuetype=function(p,t) assert(t=="via.Ray") local c={} for k,v in pairs(p.t) do c[k]=v end return floats(c) end
local function shot() local r=floats{[0]=0.0,[4]=1.6,[8]=0.0,[16]=0.0,[20]=0.0,[24]=-1.0} local d fire("createBullet",{0,shotgun,r,1},function(a) d=a and a[3].t or r.t return 0 end)
 eq(r.t[16],0.0,"the game's own ray untouched") return math.floor(d[16]/-d[24]*1000+0.5)/1000 end
frame_() eq(shot(),0.0,"aimbot leaves the shot alone") yaw,pitch=0,0 extra.AdditionalHorizontalRotation,extra.AdditionalVerticalRotation=0.0,0.0
set("Silent aim",true) set("Triggerbot",false) HURT=nil frame_() eq(extra.AdditionalHorizontalRotation,0.0,"silent: view stays") eq(shot(),-0.1,"silent: shot goes to the nearest enemy")
mine_=false eq(shot(),0.0,"silent: only the player's guns") mine_=true
local parts={} local barrel=obj("barrel",{get_Valid=true,get_Name="sm70_barrel",get_Components={get_elements=function() return parts end}}) local bt=obj("bt",{get_GameObject=barrel}) bt.m.get_Root=bt barrel.m.get_Transform=bt
parts[1]={get_type_definition=function() return {is_a=function(_,t) return t=="app.HitController" end} end}
set("Only visible",false) HURT,WALL={barrel,near.go},{barrel} frame_() eq(shot(),0.0,"silent: barrel under the crosshair")
HURT={near.go,barrel} frame_() eq(shot(),-0.1,"silent: enemy in front of it") barrel.m.get_Name="em1240_00" HURT={barrel} frame_() eq(shot(),-0.1,"silent: the dead looked past") barrel.m.get_Name="sm70_barrel"
local part=table.remove(parts) frame_() eq(shot(),-0.1,"silent: plain scenery ignored") parts[1]=part
do local gone="sol_lua_push: 2071668662672 is not a managed object" HURT,WALL={gone,barrel},{gone,barrel} frame_() eq(shot(),0.0,"destroyed object in the ray skipped") eq(ERR,nil,"and no error")
barrel.m.get_Valid=false HURT,WALL={barrel},{barrel} frame_() eq(shot(),-0.1,"invalid object in the ray skipped") barrel.m.get_Valid=true HURT,WALL={barrel,near.go},{barrel} end
set("Triggerbot",true) eq(frame_() or frame_(),false,"silent trigger: not at objects") HURT=nil WALL={wall} eq(frame_() or frame_(),false,"silent trigger: not at walls")
WALL=nil eq(frame_() or frame_(),true,"silent trigger: enemy off the crosshair") aiming=false eq(frame_() or frame_(),false,"silent trigger: only while aiming") eq(shot(),0.0,"silent: only while aiming") aiming=true
local crow=enemy(0,-5,true,"em3000_00") crow.go.m.get_Name="em3000_00" S["app.EnemyManager"].m["getActiveEnemy()"]=list{near.conf,crow.conf} HURT={crow.go} WALL={crow.go} tick() tick() frame_() eq(shot(),0.0,"silent: an animal under the crosshair")
S["app.EnemyManager"].m["getActiveEnemy()"]=list{near.conf,far.conf} WALL=nil frame_() near.dead=true eq(shot(),0.0,"silent: not at the dead") near.dead=false
set("Silent aim",false) set("Only visible",true) set("Aimbot",false) HURT={near.go} yaw,pitch=0,0 saved.aim_smooth=smooth sdk.to_valuetype,sdk.to_ptr,sdk.to_managed_object=oldvt,toptr,toobj tick() tick() frame_() eq(ERR,nil,"no silent aim errors") end
loaded=false eq(frame_(),false,"not with an empty gun") rifle.m.get_isLoadNumInfinity=true eq(frame_(),true,"unless it never runs out") loaded=true
PAUSE=true eq(frame_(),false,"not while paused") PAUSE=false eq(frame_(),true,"fires again")
KEYS={[0x6E]=true} frame() KEYS={} frame() eq(saved.triggerbot,false,"triggerbot hotkey") eq(frame_(),false,"stops when turned off") eq(ERR,nil,"no triggerbot errors")
local ahead=now-real() os.clock=function() return real()+ahead end sdk.to_int64=toint sdk.find_type_definition=fd cont.m.get_equipController=equip HURT=nil set("Aimbot",true) far.dead=true tick() end
local blob=enemy(0.5,-8,false) S["app.EnemyManager"].m["getActiveEnemy()"]=list{blob.conf} saved.aim_smooth=0.0 yaw,pitch=0,0 tick() late() step() eq(off(blob,1.0)<0.01,true,"enemy without joints")
KEYS={[0x69]=true} frame() KEYS={} frame() eq(saved.esp,false,"ESP hotkey") KEYS={[0x60]=true} frame() KEYS={} frame() eq(saved.aimbot,false,"aimbot hotkey")
step() eq(#shapes,0,"all off again") eq(ERR,nil,"no targeting errors")
set("ESP",true) set("Aimbot",true) step() eq(count("outline_rect"),1,"back on") local tries=0
blob.dc.m.get_isDead=function() tries=tries+1 error("caught (...) exception",0) end step() eq(tries,1,"stops at the first engine error") for _=1,5 do step() end eq(tries,1,"and does not try again") eq(#shapes,0,"nothing left on screen")
ERR=nil set("ESP",false) set("Aimbot",false) end
do -- fire rate, The Mercenaries, extra content
local real=os.clock local now=real() os.clock=function() return now end local function near(a,b,w) eq(math.abs(a-b)<0.001,true,w) end
local READYSEQ,ACCEPT local g g=obj("g",{get_isPlayerEquip=true,setReadyShootBySequence=function(v) READYSEQ=v end,get_shootableTime=function() return 0.4/saved.fire_rate end})
local other=obj("og",{get_isPlayerEquip=false}) local pg=obj("pg",{get_weaponGun=g,set_isAttackAccepted=function(v) ACCEPT=v end})
set("Time stands still",false) local shot=function() fire("shoot",{0,pg.addr},r(0)) end
eq(fire("get_shootableTime",{0,g.addr},r(0.4)),0.4,"fire rate normal") shot() now=now+0.5 tick() eq(READYSEQ,nil,"animation left alone")
saved.fire_rate=4.0 near(fire("get_shootableTime",{0,g.addr},r(0.4)),0.1,"four times as fast") eq(fire("get_shootableTime",{0,other.addr},r(0.4)),0.4,"other guns unchanged")
shot() now=now+0.05 tick() eq(READYSEQ,nil,"not before the interval is over") now=now+0.06 tick() eq(READYSEQ and ACCEPT,true,"next shot allowed") READYSEQ=nil now=now+2 tick() tick() eq(READYSEQ,nil,"only shortly after a shot") saved.fire_rate=1.0
local fd=sdk.find_type_definition local tf={AdjustTimeSec=0.0} local clock=90.0 local M={}
sdk.find_type_definition=function(t) if t~="app.MercenariesUtility" then return fd(t) end return {get_method=function(_,m) return {call=function() return M[m] end} end} end
set("Time stands still",true) tick() click("Max score") eq(ERR,nil,"nothing happens outside The Mercenaries")
M.get_CacheTimeController=obj("tc",{get_Valid=true,get_remainTimeSec=function() return clock+tf.AdjustTimeSec end},tf)
local function left() return clock+tf.AdjustTimeSec end
tick() for _=1,20 do clock=clock-0.5 tick() end near(left(),90,"time stands still") clock=clock+30 tick() clock=clock-0.5 tick() near(left(),120,"orbs still add time")
clock=clock-60 tick() near(left(),60,"a new time limit is accepted") set("Time stands still",false) clock=clock-1 tick() near(left(),59,"runs again when off")
click("+60##merc_time") near(left(),119,"add time")
local left_,over=1.0,false M.get_CacheComboManager=obj("cm",{get_Valid=true,get_comboCount=5},{ComboTimer=obj("t",{get_isSet=true,get_isOver=function() return over end,get_timeSec=8.0,set_timerSec=function(v) left_=v end})})
tick() eq(left_,1.0,"combo untouched when off") set("Combos never end",true) tick() eq(left_,8.0,"combo timer refilled") left_=0.0 over=true tick() eq(left_,0.0,"finished combo stays finished") set("Combos never end",false)
local sc={totalScore=1000,currentAreaScore=100,currentAreaTimeScore=0,currentAreaEarnedMoneyScore=0} local m={setTotalScore=function(v) sc.totalScore=v end}
for k in pairs(sc) do m["get_"..k]=function() return sc[k] end m["set_"..k]=function(v) assert(math.type(v)=="integer") sc[k]=v end end local box=obj("box",m)
local function award(n) fire("execute",{0,box.addr},function() sc.totalScore=sc.totalScore+n sc.currentAreaScore=sc.currentAreaScore+n return 7 end) end
award(50) eq(sc.totalScore,1050,"score normal") saved.merc_score=10.0 award(50) eq(sc.totalScore,1550,"score multiplied") eq(sc.currentAreaScore,650,"area score too")
fire("execute",{0,box.addr},function() sc.totalScore=sc.totalScore+20 sc.currentAreaTimeScore=20 end) eq(sc.totalScore,1750,"time bonus in total") eq(sc.currentAreaTimeScore,200,"time bonus itself") award(900000) award(900000) eq(sc.totalScore,9999999,"capped") saved.merc_score=1.0
sc.totalScore=5 M.get_CacheScoreManager=obj("sm",{get_Valid=true},{ScoreContainer=box}) click("Max score") eq(sc.totalScore,9999999,"max score")
local gf={AvailableEnemyCount=12} local hide=obj("hide",{get_owner=obj("goal",{},gf)}) local seen local function check() return fire("update",{0,hide.addr},function() seen=gf.AvailableEnemyCount return 3 end) end
check() eq(seen,12,"goal waits for kills") set("Goal appears at once",true) eq(check(),3,"result passed on") eq(seen,0,"goal needs no kills") eq(gf.AvailableEnemyCount,12,"real count kept") set("Goal appears at once",false)
local has,log_={[2]=true},{} local function unit(id,price) return obj("u",{get_galleryID=id,get_priceTypeHash=price}) end local cpm=S["app.CPManager"].m
cpm.assortments=list{unit(1,1948795948),unit(2,1948795948),unit(3,2960113118)} cpm.hasItem=function(id) return has[id]==true end
cpm.open=function(id) log_[#log_+1]="o"..id end cpm.unlock=function(id) log_[#log_+1]="u"..id end cpm.buy=function(id,free,dlc) assert(free==true and dlc==0) has[id]=true log_[#log_+1]="b"..id end
click("Unlock all extra content") eq(table.concat(log_," "),"o1 u1 b1","only missing CP items, free of charge") eq(has[3],nil,"DLC items left alone")
local said,text={},imgui.text imgui.text=function(s) said[s]=true end ui() eq(said["Extra content: 1 unlocked, 1 already owned"],true,"new and owned items reported")
click("Unlock all extra content") ui() eq(said["You already own all 2 extra content items"],true,"says when everything is owned")
has[1]=nil cpm.buy=function() end click("Unlock all extra content") ui() eq(said["Extra content: 0 unlocked, 1 already owned, 1 FAILED"],true,"failures reported") imgui.text=text
os.clock=real sdk.find_type_definition=fd eq(ERR,nil,"no errors in the new options") end
-- The same pages with draw lists.
do local plain,drawn=imgui,0
local canvas=setmetatable({},{__index=function(_,n) return function(_,...) for i=1,select("#",...) do assert(select(i,...)~=nil,n) end drawn=drawn+1 end end})
imgui=setmetatable({get_window_draw_list=function() return canvas end,push_font_size=function() end,
 invisible_button=function(l) return l==NAV or CLICK[l] end},{__index=plain})
ERR=nil ui() ui() eq(ERR,nil,"drawn pages: no errors") eq(drawn>100,true,"pages are drawn")
local was=saved.god_mode click("God mode") eq(saved.god_mode,not was,"drawn switch toggles") click("God mode") eq(saved.god_mode,was,"and back")
click("X##close") eq(saved.show_window,false,"window can be closed") drawn=0 ui() eq(drawn,0,"nothing drawn while closed")
imgui=plain set("Show the trainer window",true) eq(saved.show_window,true,"window can be reopened") end
-- Play as: folders are made active by hand, as the game does it over several frames.
do local fd,real,now=sdk.find_type_definition,os.clock,1000 os.clock=function() return now end
local function folder(name,path) local f={active=false,on=0} f.o=obj(name,{get_Name=name,get_Path=path or name,get_Active=function() return f.active end,get_Activating=false,get_Exist=function() return f.missing~=true end,
 activate=function() f.on=f.on+1 end,["activate(System.Boolean)"]=function() f.on=f.on+1 end,deactivate=function() f.off=true end}) return f end
local blank,a,b,home=folder("Blank"),folder("trainer_chris_c02"),folder("trainer_heisenberg_c02_tps"),folder("c02_Player","Chapter/Chapter2/c02_Player")
blank.o.m.get_Child=function() return a.o end a.o.m.get_Next=function() return b.o end b.o.m.get_Next=function() return nil end
sdk.find_type_definition=function(t) if t~="via.SceneManager" then return fd(t) end return {get_method=function(_,m) return {call=function() return obj("scene",{findFolder=function(n) return n=="Blank" and blank.o end,set_TimeScale=function() end}) end} end} end
local n,scenes,sac=0 local started
local other=folder("c02_Terrain") other.o.m.get_Next=function() return home.o end
local level=obj("level",{get_Folder=obj("chapter folder",{get_Child=other.o})})
local function chapter() n=n+1 scenes={Player=home.o} started=nil
 sac=obj("sac"..n,{get_GameObject=level},{Scenes=obj("scenes",{ContainsKey=function(k) return scenes[k]~=nil end,get_Item=function(k) return scenes[k] end,set_Item=function(k,v) scenes[k]=v end})})
 sac.get_address=function() return "sac"..n end sac.m.startPlayer=function() if hooks.startPlayer[1]({0,sac})~="skip" then started=scenes.Player end end ptr[sac]=sac end
local function start() sac.m.startPlayer() end
chapter() start() eq(started,home.o,"Ethan loads as usual") eq(blank.on,0,"nothing touched for Ethan")
NAV="Player##nav" ui() local combo=imgui.combo imgui.combo=function(l,v,t) if l=="##Character" then return true,2 end return combo(l,v,t) end ui() imgui.combo=combo eq(saved.character,2,"Chris chosen")
chapter() start() eq(started,nil,"loading waits for the list") eq(blank.on>0,true,"list requested") tick() eq(started,nil,"still waiting")
blank.active=true tick() eq(started,a.o,"Chris loads instead") a.active=true tick() eq(a.off,nil,"and stays") eq(ERR,nil,"no errors in play as")
-- Changing the view: Chris of the other view is still loaded, in a folder the game does not unload.
local tps=folder("trainer_chris_c02_tps") b.o.m.get_Next=function() return tps.o end tps.o.m.get_Next=function() return nil end
home.o.m.get_Path="ChapterTPS/c02_Player" chapter() start() eq(started,nil,"the next player waits for the last one") eq(a.off,true,"which is unloaded") tick() eq(started,nil,"still loaded")
a.active=false tick() eq(started,tps.o,"then Chris for third person loads") eq(tps.off,nil,"and stays") tps.active=true tick()
home.o.m.get_Path="Chapter/c02_Player" chapter() start() eq(started,nil,"the same the other way") eq(tps.off,true,"unloaded too") now=now+11 tick() eq(started,a.o,"does not wait forever")
-- To the main menu, where no player loads: both have to go with the chapter.
a.active,tps.active,a.off,tps.off=true,true,nil,nil started=nil hooks.deleteAllScene[1]({}) eq(a.off and tps.off,true,"everyone leaves with the chapter") tick() eq(started,nil,"and nobody loads in the menu")
tps.active=false chapter() start() eq(started,nil,"the same Chris has to be gone first") a.active=false tick() eq(started,a.o,"before he loads again") a.active=true tick()
a.off=nil hooks.msgPreChangeViewDeactivateWorkFolder[1]({}) eq(a.off,true,"leaves when the view changes too") a.active=false chapter() start() eq(started,a.o,"and comes back")
blank.active=false hooks.deleteAllScene[1]({}) blank.active=true eq(ERR,nil,"nothing to unload, no error")
tps.active=false a.active=true tick() a.off=nil eq(ERR,nil,"no errors changing the view")
chapter() scenes={} start() eq(ERR,nil,"scenes without a player are left alone")
a.active=false home.o.m.get_Name="c01_Player" chapter() start() eq(started,home.o,"prologue only with Whole story") home.o.m.get_Name="c02_Player"
a.active=false chapter() start() eq(started,a.o,"swapped again") now=now+61 tick() eq(started,home.o,"usual character after a timeout") eq(a.off,true,"stuck one stopped") eq(ERR~=nil,true,"and reported") ERR=nil
a.missing=true chapter() start() eq(started,home.o,"missing files: usual character") eq(ERR~=nil,true,"reported too") ERR=nil a.missing=nil
blank.active=false chapter() start() now=now+11 tick() eq(started,home.o,"list never loads: usual character") ERR=nil blank.active=true
ui() imgui.combo=function(l,v,t) if l=="##Character" then return true,1 end return combo(l,v,t) end ui() imgui.combo=combo
a.active=true chapter() start() eq(started,nil,"Ethan waits until Chris is gone") a.active=false tick() eq(started,home.o,"back to Ethan") eq(ERR,nil,"no errors after going back")
-- Saved position, camera, weapon and health exist once for Ethan and once for Chris.
local names={"savePosition","saveCameraDir","saveEquipWpRightID","saveHealth"}
local function info(id,main,chris) local d={savePlayerID=id} for _,k in ipairs(names) do d[k]=main..k d[k.."Pl2000"]=chris..k end
 local m={} for k in pairs(d) do m["get_"..k]=function() return d[k] end m["set_"..k]=function(v) d[k]=v end end
 local o=obj("info",m) ptr[o]=o hooks.ProxyToProxy[1]({0,"dest",o}) return d end
local function has(d,main,chris) for _,k in ipairs(names) do if d[k]~=main..k or d[k.."Pl2000"]~=chris..k then return false end end return true end
local E,C=0x70F86523,0x460AEF10
eq(has(info(E,"e","c"),"e","c"),true,"Ethan's own save is left alone")
local d=info(C,"e","c") eq(has(d,"c","c"),true,"Ethan continues a save made as Chris") eq(d.savePlayerID,E,"as Ethan")
imgui.combo=function(l,v,t) if l=="##Character" then return true,2 end return combo(l,v,t) end ui() imgui.combo=combo a.active=true chapter() start() eq(started,a.o,"Chris again")
-- As the game does it: savePlayerID decides which set is copied, Chris reads the second one.
local function placed(d) return d.savePlayerID==C and d.savePositionPl2000 or "0,0,0" end
d=info(E,"e","c") eq(has(d,"e","e"),true,"Chris continues Ethan's save") eq(placed(d),"esavePosition","Chris stands where Ethan saved") eq(has(info(C,"e","c"),"e","c"),true,"Chris continues his own")
-- Loading again in the same chapter: the game still has Chris's folder.
local function pick(i) imgui.combo=function(l,v,t) if l=="##Character" then return true,i end return combo(l,v,t) end ui() imgui.combo=combo end
tick() eq(scenes.Player,a.o,"the game keeps Chris's folder") started=nil start() eq(started,a.o,"Chris again after loading again") eq(placed(info(E,"e","c")),"esavePosition","and in the right place") tick()
pick(1) started=nil a.active=false start() eq(started,home.o,"back to Ethan without restarting") tick() pick(2) start() eq(started,a.o,"and to Chris") a.active=true tick()
cbs.on_script_reset() CFG=saved cbs={} dofile(SCRIPT) tick() started=nil start() eq(started,a.o,"Chris after a script reset") eq(placed(info(E,"e","c")),"esavePosition","in the right place too") tick()
-- Chris from the Mercenaries has the same player ID, so he reads the same saved values.
local m=folder("trainer_mercchris_c02") tps.o.m.get_Next=function() return m.o end m.o.m.get_Next=function() return nil end
-- His Onslaught bar has to be registered first, and files arrive empty.
local units,known,loadedbar,reg={},false,false,0 local holder=obj("holder",{},{Units=list(units)}) holder.add_ref=function(x) return x end
sdk.create_userdata=function(t,f) if t~="app.GUIPrefabHolder" then local o o=obj(t,{optimize=function() o.opt=true end},setmetatable({},{__index=function() return list(ITEM_FILES) end})) o.add_ref=function(x) return x end return o end assert(f:find("RogueGE.user",1,true)) return holder end
local gm=S["app.GUIManager"] local bar=obj("bar",{get_prefab=obj("pf",{get_Ready=function() return loadedbar end,set_Standby=function() end})})
local asked_bar gm.m.findGUIData=function(id) asked_bar=id return known and bar or nil end gm.m["register(app.GUIPrefabHolder)"]=function(x) assert(x==holder) reg=reg+1 known=true end
-- His weapons too: without their files his body never loads, and nobody is there to play.
local realspecs,arrived,standby=S["app.ItemSpecification"],{},{} ITEM_FILES[1]=1
S["app.ItemSpecification"]=obj("specs",setmetatable({findItemSpec=function() return obj("blank",{get_itemID=0}) end,findPrefab=function(id) return obj("pf",{get_Ready=function() return arrived[id]~=false end,set_Standby=function() standby[id]=true end}) end},{__index=function() return function() end end}))
pick(3) a.active=false chapter() started=nil start() eq(started,nil,"he waits for the bar's file") eq(reg,0,"an empty file is not registered")
units[1]=1 tick() eq(reg,1,"registered once it has loaded") eq(started,nil,"and waits for the bar itself") loadedbar=true tick() eq(started,m.o,"Mercenaries Chris loads") eq(asked_bar,0xE2E93FE2,"with his own gauge") eq(reg,1,"registered once") eq(placed(info(E,"e","c")),"esavePosition","where Ethan saved") m.active=true tick() m.active=false
known=false gm.m.findGUIData=function() error("boom") end chapter() started=nil start() eq(started,m.o,"he still loads without a bar") eq(ERR~=nil and ERR:find("no gauge on the HUD",1,true)~=nil,true,"and it is reported") ERR=nil m.active=true tick() m.active=false
known=true gm.m.findGUIData=function(id) asked_bar=id return bar end
pick(5) chapter() b.o.m.get_Name="trainer_dimitrescu_c02" loadedbar=false started=nil start() eq(started,nil,"Dimitrescu waits for her gauge") loadedbar=true tick() eq(started,b.o,"then loads") eq(asked_bar,2170532026,"the Thrill gauge") b.active=true tick() b.active=false
pick(4) chapter() b.o.m.get_Name="trainer_heisenberg_c02" start() do local h=info(E,"e","c") eq(h.saveEquipWpRightID,0,"Heisenberg starts with empty hands") end eq(started,b.o,"Heisenberg loads") d=info(E,"e","c") d.saveEquipWpRightID="esaveEquipWpRightID" eq(has(d,"e","c") and d.savePlayerID==E,true,"with Ethan's values") eq(asked_bar,3654631011,"and his crosshair") b.active=true tick() b.active=false
arrived[60032368]=false chapter() started=nil start() eq(started,nil,"Heisenberg waits for his sawblades") eq(standby[60032368],true,"which are asked for") now=now+5 tick() eq(started,nil,"still waiting")
arrived[60032368]=nil tick() eq(started,b.o,"loads once they are there") b.active=true tick() b.active=false eq(ERR,nil,"no error for a slow file")
arrived[60032368]=false chapter() started=nil b.on=0 start() now=now+25 tick() eq(started,home.o,"files that never arrive: the usual character, not the void") eq(scenes.Player,home.o,"for good") eq(b.on,0,"his folder is never touched")
eq(ERR~=nil and ERR:find("sawblades",1,true)~=nil and ERR:find("Restart the game",1,true)~=nil,true,"and it says what to do") ERR=nil home.active=true tick() home.active=false arrived={}
S["app.ItemSpecification"]=realspecs ITEM_FILES[1]=nil
gm.m.findGUIData=nil gm.m["register(app.GUIPrefabHolder)"]=nil sdk.create_userdata=nil
pick(1) a.active=false
home.o.m.get_Name="c03_2_Player" chapter() start() eq(has(info(C,"e","c"),"e","c"),true,"the ending keeps the game's own rules") eq(ERR,nil,"no errors with saved data")
sdk.find_type_definition=fd os.clock=real end
-- Scenes look for Ethan by name. They get the current character when he is not there.
do local toptr,comps,path=sdk.to_ptr,go.m.get_Components,nil sdk.to_ptr=function(v) return v end
local E,C,H=0x70F86523,0x460AEF10,0x98E4B27F local there,asks={},0
go.m.get_Folder=obj("folder",{get_Path=function() return path end})
local own=C local def=obj("def",{get_objectName=obj("on",{get_nameHash=function() return own end})},{isa="app.ObjectDefinition"})
local list_=comps().get_elements() go.m.get_Components=function() return {get_elements=function() return {list_[1],def,list_[2]} end} end
local gom gom=obj("gom",{findObjects=function(h,q) asks=asks+1 assert(q==nil) local a={0,gom.addr,h,0} hooks.findObjects[1](a) assert(a[3]==h) return obj("l",{get_Count=there[h] or 0}) end})
local function look(h) local a={0,gom.addr,h,0} hooks.findObjects[1](a) return a[3] end
local function load(p,n) path,own=p,n PL=false tick() PL=true tick() end
load("Blank/trainer_mercchris_c02/x",C) eq(look(E),C,"a scene for Ethan gets Chris") eq(look(C),C,"Chris by his own name") eq(look(5),5,"other names are left alone")
there[E]=1 eq(look(E),E,"the real Ethan comes first") there[E]=nil eq(look(E),C,"and again")
load("Blank/trainer_heisenberg_c03_1/x",H) eq(look(C),H,"in Chris's section he is replaced") eq(look(E),E,"Ethan is not") load("Blank/trainer_heisenberg_c02_tps/x",H) eq(look(E),H,"third person")
asks=0 load("Level/c03_1_Player/x",C) eq(look(E),E,"the usual character changes nothing") eq(asks,0,"not even a second search")
load("Blank/trainer_chris_c02/x",C) gom.m.findObjects=function() error("boom") end eq(look(E),E,"left alone after an error") gom.m.findObjects=function() return obj("l",{get_Count=0}) end eq(look(E),C,"and tried again")
-- The Mercenaries characters need that mode's items to attack
cbs.on_script_reset() CFG=saved cbs={} dofile(SCRIPT)
local VIEW,MOVING="BootFlow",false S["app.SceneTransitionManager"]=obj("stm",{get_CurrentView=function() return VIEW end,get_isRunningTransition=function() return MOVING end})
do local clock,cu=os.clock,sdk.create_userdata local filled=ITEM_FILES local at=clock() os.clock=function() return at end local function step(s) at=at+(s or 2) tick() end
local loaded={} local regs,bag,ready,full,made={},{},false,false,{} local FISTS,HAMMER,CLAWS,WINE=2259141504,118356972,2585510061,1891481253
sdk.create_userdata=function(t) local o o=obj(t,{optimize=function() o.opt=true end},setmetatable({},{__index=function() return list(filled) end})) o.add_ref=function(x) return x end return o end
local oldspecs,oldim=S["app.ItemSpecification"],S["app.InventoryManager"]
local specs={findItemSpec=function() return regs.n and obj("spec",{get_itemID=HAMMER}) or obj("blank",{get_itemID=0}) end,findPrefab=function(id) return obj("pf",{get_Ready=function() return ready end,set_Standby=function() end}) end}
for _,n in ipairs{"register(app.ItemSpecificationData)","register(app.CustomizeItemSpecificationData)","register(app.InventoryItemPrefabHolder)","registerTPS"} do specs[n]=function(o) assert(o) if n:find("Specification") then assert(o.opt,"optimize first") end regs[#regs+1]=n regs.n=true end end
S["app.ItemSpecification"]=obj("specs",specs)
local bagobj=obj("bag",{hasItem=function(id,hidden) assert(hidden==false,"they do not see hidden items") return bag[id]~=nil end})
S["app.InventoryManager"]=obj("im",{get_activeInventory=bagobj,createAndAddItem=function(id,n,ammo,much) loaded[id]=ammo.." "..much made[#made+1]=id if not full then bag[id]=n end end})
local function char(n) saved.character=n end
local gm=S["app.GUIManager"] local comp,icons,names=nil,0,0 sdk.create_resource=function(t,f) if t=="via.effect.EffectResource" then local r r={add_ref=function() return r end,create_holder=function() return r end} return r end assert(t=="via.gui.MessageResource" and f=="Message/GUI/ui_MercenariesPlus.msg") local r r={add_ref=function() return r end,create_holder=function(_,h) assert(h=="via.gui.MessageResourceHolder") local o o={add_ref=function() return o end} return o end} return r end
gm.m["register(app.ItemIconData)"]=function(d) assert(d) icons=icons+1 end
gm.m.get_GameObject=obj("guigo",{["getComponent(System.Type)"]=function() return comp end,["createComponent(System.Type)"]=function(t) assert(t=="via.gui.AdditionalMessage") comp=obj("messages",{addMessage=function(h) assert(h) names=names+1 end}) return comp end})
char(1) load("Level/c02_Player/x",E) step() eq(#regs,0,"nothing for Ethan") eq(#made,0,"no items either")
char(3) step() eq(#regs,0,"nothing while the game starts") filled[1]=1 step(9) step(9) eq(#regs,0,"however long that takes") VIEW="MainMenu" MOVING=true step(9) step(9) eq(#regs,0,"or while it switches") MOVING=false filled[1]=nil step() step() step() eq(#regs,0,"empty files are not registered") filled[1]=1 step() eq(#regs,4,"registered before he loads") ERR=nil eq(#made,0,"nothing given to Ethan") step() eq(#regs,4,"once") eq(icons,1,"icons registered once") eq(names,1,"names too")
load("Blank/trainer_mercchris_c02/x",C) step() eq(#made,0,"waits for the prefab") ready=true step() eq(bag[FISTS],1,"Chris gets his fists") eq(#made,7,"and his guns, knife and ammo") eq(loaded[612651109],"1667590199 100","the rifle is loaded") step() eq(#made,7,"once") bag[3047784958]=nil bag[1667590199]=nil step() eq(bag[3047784958],nil,"used up handgun ammo is not replaced") eq(bag[1667590199],100,"rifle ammo is, the story has none")
bag={} step() eq(bag[FISTS],1,"back again after the story takes it")
bag={} made={} load("Blank/trainer_heisenberg_c02_tps/x",H) step() eq(bag[HAMMER],1,"Heisenberg's hammer") eq(#made,6,"all his items") eq(bag[1173413721],1,"with the flashbang launcher") eq(bag[1839283402],2,"and two flashbangs")
bag={} made={} load("Blank/trainer_dimitrescu_c02/x",H) step() eq(bag[CLAWS],1,"Dimitrescu's claws") eq(bag[WINE],2,"and wine") eq(#made,4,"all her items") bag[WINE]=nil step() eq(bag[WINE],nil,"used up wine is not replaced")
eq(ERR,nil,"no errors with items") 
-- flashbangs come back one a minute, up to two, and at once with the button
do local FL=1839283402 local total,items=inv.m.getTotalStackSize,inv.m.get_items
inv.m.getTotalStackSize=function(id) return bag[id] or 0 end
inv.m.get_items=function() local t={} if bag[FL] then t[1]=obj("i",{get_work=obj("w",{get_itemID=FL,get_isHidden=false,get_stackSize=bag[FL],set_stackSize=function(n) bag[FL]=n end})}) end return list(t) end
bag={} made={} load("Blank/trainer_heisenberg_c02_tps/x",H) step() eq(bag[FL],2,"starts with two") bag[FL]=1 for _=1,28 do step() end eq(bag[FL],1,"not before a minute")
for _=1,4 do step() end eq(bag[FL],2,"one back") for _=1,40 do step() end eq(bag[FL],2,"never more") bag[FL]=nil for _=1,32 do step() end eq(bag[FL],1,"back from none, one at a time") for _=1,32 do step() end eq(bag[FL],2,"then the second")
bag[FL]=nil saved.x=nil click("Refill now") eq(bag[FL],2,"the button gives both") bag[FL]=1 click("Refill now") eq(bag[FL],2,"or what is missing") eq(ERR,nil,"no errors with refills")
do local b,seen=imgui.button,{} imgui.button=function(l,...) seen[l]=true return b(l,...) end ui() eq(seen["Max score"],nil,"options of the mode are hidden for him") load("Level/c02_Player/x",E) step() seen={} ui() eq(seen["Max score"],true,"and shown for Ethan") eq(seen["Refill now"],nil,"who has no supplies") imgui.button=b end
inv.m.getTotalStackSize,inv.m.get_items=total,items end
-- adding works but the game throws afterwards, with all quick slots taken
do local im=S["app.InventoryManager"] local add=im.m.createAndAddItem im.m.createAndAddItem=function(...) add(...) error("Invoke threw an exception") end
bag={} made={} load("Blank/trainer_heisenberg_c02/x",H) step() eq(#made,6,"all items at once") eq(ERR,nil,"and nothing reported") im.m.createAndAddItem=add end
-- the game missed him while loading: no rooms around him
do local asked,wait=0,true local room_fields={PlMoveController=false} local rooms rooms=obj("rooms",{get_CannotUpdate=function() return wait end,requestEnableUpdate=function() asked=asked+1 if asked==2 then room_fields.PlMoveController=1 end end},room_fields) S["app.EnvSceneManager"]=rooms
load("Blank/trainer_heisenberg_c02_tps/x",H) step() step() eq(asked,0,"not before the game itself asked") wait=false step() eq(asked,1,"asks again") step() eq(asked,2,"until he is found") step() eq(asked,2,"then stops") eq(ERR,nil,"without errors")
room_fields.PlMoveController=false load("Level/c02_Player/x",E) step() step() eq(asked,2,"never for Ethan") S["app.EnvSceneManager"]=nil end
-- a blade that lost its "loading" status is cancelled, a normal one is left alone
do local cancels,loading,st=0,true,{CurrentState=1} local cc=obj("shells",{requestInterruptLoading=function() cancels=cancels+1 st.CurrentState=0 end},st)
local old,olds=cont.m.get_scrapBulletController,status.m.get_isLoadingScrap cont.m.get_scrapBulletController=function() return cc end status.m.get_isLoadingScrap=function() return loading end
load("Blank/trainer_heisenberg_c02_tps/x",H) step() step() step() eq(cancels,0,"charging is left alone") loading=false step() eq(cancels,0,"not at once") step() eq(cancels,1,"a stuck blade is cancelled") step() step() eq(cancels,1,"once") eq(ERR,nil,"without errors")
st.CurrentState=1 load("Level/c02_Player/x",E) step() step() step() eq(cancels,1,"never for Ethan") cont.m.get_scrapBulletController,status.m.get_isLoadingScrap=old,olds end
-- healing cleans up twice, the second time without the item: that must not fail for ever
do local item,done,said=nil,true,0 local oldeq=cont.m.get_equipController cont.m.get_equipController=function() return obj("equip",{get_usingItem=function() return item end}) end
local use=obj("use",{}) use.get_field=function(_,f) if f=="isUseItemCompleted" then return done end end use.set_field=function(_,f,v) eq(f,"isUseItemCompleted","only that") done=v said=said+1 end
local cleanup=hooks["<processUseItem>b__3"] eq(cleanup~=nil,true,"healing cleanup is hooked") ERR=nil load("Blank/trainer_heisenberg_c02_tps/x",H) step()
item=obj("item",{}) eq(cleanup[1]({0,use.addr}),nil,"the first cleanup runs") eq(done,true,"unchanged") item=nil eq(cleanup[1]({0,use.addr}),nil,"the second runs too") eq(done,false,"but does not ask for the item") cleanup[1]({0,use.addr}) eq(said,1,"once")
eq(cleanup[2](7),7,"result kept") eq(ERR,nil,"without errors") cont.m.get_equipController=oldeq end
-- Lady Dimitrescu is a scaled up body: normal size in scripted scenes, full size otherwise
do local near=hooks.GetNearestInteractObj local wide,body=0.4,1.8 local crouch,head,stand,oldcrouch=false,false,2.45,status.m.get_isCrouch status.m.get_isCrouch=function() return crouch end local y,event,claw,grab,height,sizes=-7.01,false,false,false,2.45,{} local oldvt,oldev=sdk.to_valuetype,status.m.get_isEventActionActive
sdk.to_valuetype=function(p,t) assert(p==700 and t=="via.vec3") local v={y=y} return {get_field=function(_,f) return v[f] end,set_field=function(_,f,n) v[f]=n end,address=function() return v end} end
status.m.get_isEventActionActive=function() return event end status.m.get_isClawGrappleAction=function() return claw end
local oldcore,oldmove,oldtr=cont.m.get_characterCore,cont.m.get_moveController,tr.m.set_LocalScale
cont.m.get_characterCore=obj("core",{isPlayingGrapple=function() return grab end}) cont.m.get_moveController=obj("move",{get_ControllerHeight=function() return height end,setCharacterControllerHeight=function(h,s) eq(s>0,true,"or the game forgets it") height=h end,get_OriginalControllerHeight=function() return stand end,set_OriginalControllerHeight=function(h) stand=h end,get_IsSubAdjust=function() return head end,set_IsSubAdjust=function(v) head=v body=stand end},{CharacterController=obj("body",{get_Height=function() return body end,set_Height=function(h) body=h end,set_Radius=function(r) wide=r end})})
tr.m.set_LocalScale=function(v) assert(v.x==v.y and v.y==v.z) sizes[#sizes+1]=v.x end
local function said() local r=table.concat(sizes,",") sizes={} return r end
local function from(crouch) local a={0,1,2,700,0,crouch or 0} near[1](a) return a[4]==700 and y or a[4].y end
load("Blank/trainer_dimitrescu_c02/x",H) ERR=nil tick() eq(said(),"1.5","full size when free") eq(height,1.8,"but fits through doors") height=1.0 tick() eq(height,1.0,"crouching left alone") eq(stand,1.8,"stands up where others can")
head=true tick() eq(head,true,"her other collision is kept") crouch=true tick() eq(said(),"0.65","crouches as low as others crawl") eq(head,false,"without the one around her head") eq(body,0.8,"and low enough") body=1.8 tick() eq(body,0.8,"kept low") body=0.5 tick() eq(body,0.5,"never raised") event=true tick() eq(said(),"1.0","normal size in a scene, even crouching") event=false tick() eq(said(),"0.65","and low again") local second=hooks.enableSubAdiust[1] eq(second({0,1}),"skip","no second collision") crouch=false body=1.8 eq(second({0,1}),nil,"allowed when standing") tick() eq(body,1.8,"standing is left alone") tick() eq(said(),"1.5","and stands up tall")
eq(hooks.requestSideWalkEnd,nil,"no hook on the empty function") local clock,at=os.clock,os.clock() os.clock=function() return at end local squeeze,inside=hooks.requestSideWalk[1],hooks.onOverlappingSync[1] inside({0,1}) tick() eq(wide,0.4,"the area alone does nothing") eq(squeeze({0,1}),nil,"the gap request runs") tick() eq(wide,0.15,"thin in a gap") for _=1,100 do at=at+0.4 inside({0,1}) tick() end eq(wide,0.15,"for as long as she is in it") at=at+0.6 tick() eq(wide,0.4,"wide after it")
squeeze({0,1}) tick() at=at+21 tick() eq(wide,0.4,"not thin for ever") squeeze({0,1}) tick() cbs.on_script_reset() eq(wide,0.4,"wide on reset") at=at+21 tick() os.clock=clock said()
eq(math.abs(from()+7.81)<0.001,true,"prompts from a normal height") eq(from(1),-7.01,"not while crouching") eq(near[2](5),5,"prompt kept")
event=true tick() tick() eq(said(),"1.0","normal size in a scene, once") eq(from(),-7.01,"with normal eyes") event=false tick() eq(said(),"1.5","full size again")
event=true claw=true tick() eq(said(),"","her own grab at full size") claw=false grab=true tick() eq(said(),"","however it is reported") grab=false tick() said() cbs.on_script_reset() eq(said(),"1.5","full size on reset")
event=false tick() said() saved.normal_size=true tick() eq(said(),"1.0","always normal size when asked") saved.normal_size=false tick() eq(said(),"1.5","and back")
event=true height=2.45 stand=2.45 crouch=true head=true body=1.8 load("Blank/trainer_heisenberg_c02_tps/x",H) tick() eq(from(),-7.01,"not for Heisenberg") load("Level/c02_Player/x",E) tick() eq(from(),-7.01,"nor for Ethan") eq(said(),"","their size is untouched") eq(height,2.45,"and their height") eq(stand,2.45,"and what they need to stand") eq(head,true,"and their collision") eq(body,1.8,"however low") eq(hooks.enableSubAdiust[1]({0,1}),nil,"nothing skipped") squeeze({0,1}) tick() eq(wide,0.4,"nor thin") eq(ERR,nil,"no errors with size")
sdk.to_valuetype=oldvt status.m.get_isEventActionActive=oldev status.m.get_isClawGrappleAction=nil status.m.get_isCrouch=oldcrouch cont.m.get_characterCore,cont.m.get_moveController,tr.m.set_LocalScale=oldcore,oldmove,oldtr end
-- Lady Dimitrescu has no code for a First Aid Med: it heals at once, and one that is stuck is released
do local REDUCE="reduceItem(app.ItemCore.InstanceWork, System.Int32, System.Boolean)" local usehook,find=hooks.useItem[1],hooks.findQuickUseItem[2]
local oldeq,oldhp,oldfind,oldred,oldtp=cont.m.get_equipController,pd.m.get_health,inv.m.findItems,inv.m[REDUCE],sdk.to_ptr
local using,hp,reduced,found=nil,100.0,{},{} sdk.to_ptr=function(v) return v end
local function thing(id) local t={n=0,ok=true} t.work=obj("work",{},{ItemID=id}) t.o=obj("thing",{get_work=t.work,use=function(g) assert(g==go,"used by the player") t.n=t.n+1 return t.ok end}) return t end
local med,wine=thing(1429493426),thing(1891481253)
local eqc=obj("equip",{get_usingItem=function() return using end,set_usingItem=function(i) using=i end,get_equipWeaponRight=nil}) cont.m.get_equipController=function() return eqc end
pd.m.get_health=function() return hp end inv.m.findItems=function(id,hidden) eq(id,1429493426,"looks for meds") eq(hidden,false,"not hidden ones") return list(found) end inv.m[REDUCE]=function(w,n) reduced[#reduced+1]=w eq(n,1,"one at a time") end
local function again() PL=false tick() PL=true load("Blank/trainer_dimitrescu_c02/x",H) tick() end
ERR=nil using=med.o again() eq(using,nil,"a stuck med is released") using=wine.o again() eq(using,wine.o,"wine in use is left alone") using=nil
hp=40.0 eq(usehook({0,1,wine.o.addr}),nil,"her wine is the game's own") eq(usehook({0,1,med.o.addr}),"skip","a med is ours") eq(med.n,0,"not inside the hook") tick() eq(med.n,1,"it heals") eq(#reduced,1,"one is used up") eq(reduced[1],med.work,"that one")
hp=100.0 usehook({0,1,med.o.addr}) tick() eq(med.n,1,"not at full health") hp=40.0 med.ok=false usehook({0,1,med.o.addr}) tick() eq(med.n,2,"tried") eq(#reduced,1,"but kept when it did nothing")
local thrill={CurrentGaugeValue=0.0,MaxGaugeUpperLimit=1000.0,GaugeStopTimer=0.0} local vs=obj("vampire",{addGaugeValue=function(v) thrill.CurrentGaugeValue=thrill.CurrentGaugeValue+v end},thrill) local ch=cont.m.get_characterCore local oldvs=ch.m.get_VampireSystem ch.m.get_VampireSystem=vs
tick() eq(thrill.CurrentGaugeValue,0.0,"Thrill is left alone") click("Fill Thrill gauge") eq(thrill.CurrentGaugeValue,1000.0,"the button fills it") eq(thrill.GaugeStopTimer,30.0,"and holds it") click("Fill Thrill gauge") eq(thrill.CurrentGaugeValue,1000.0,"not beyond full")
thrill.CurrentGaugeValue=750.0 thrill.GaugeStopTimer=0.0 set("Thrill always full",true) tick() eq(thrill.CurrentGaugeValue>=1000.0,true,"kept full") eq(thrill.GaugeStopTimer,1.0,"without draining") set("Thrill always full",false) thrill.CurrentGaugeValue=0.0 tick() eq(thrill.CurrentGaugeValue,0.0,"until turned off") ch.m.get_VampireSystem=oldvs
eq(find(0),0,"nothing to use") found={med.o} eq(find(0),med.o,"the heal key takes a med") eq(find(77),77,"her own items go first") hp=100.0 eq(find(0),0,"no med at full health") hp=40.0 eq(ERR,nil,"no errors healing her")
cont.m.get_equipController,pd.m.get_health,inv.m.findItems,inv.m[REDUCE],sdk.to_ptr=oldeq,oldhp,oldfind,oldred,oldtp PL=false tick() PL=true tick() end

-- his Magnetic Field switches without the manager only The Mercenaries has
do local fd2=sdk.find_type_definition local manager,log2,mode,dash=nil,{},nil,0 local function note(n) return function(...) local t={n} for _,v in ipairs{...} do t[#t+1]=tostring(v) end log2[#log2+1]=table.concat(t," ") end end
local function said2() local r=table.concat(log2,", ") log2={} return r end
local NORMAL,MAGNET=obj("normal",{get_address=501}),obj("magnet",{get_address=502}) ptr[501],ptr[502]=NORMAL,MAGNET
sdk.find_type_definition=function(t) if t=="app.Pl4000.PlayerDefine.Mode" then return {get_field=function(_,f) return {get_data=function() return f=="Magnetized" and MAGNET or NORMAL end} end} end
 if t=="GameObjectExtension" then return {get_method=function(_,m) return {call=function(_,_,o,u,d) note("field")(o._n,u,d) end} end} end
 if t=="app.MercenariesUtility" then return {get_method=function(_,m) return {call=function() return m=="get_CacheAbilityManager" and manager or nil end} end} end return fd2(t) end
local function level(n) return obj("mode config",{get_moveSpeedLevel=n}) end
local core=obj("core",{get_magnetField=obj("field"),get_uniqueParameter=obj("unique",{get_modeChange=obj("config",{get_normal=level(6),get_magnetaized=level(4)})})}) ptr[503]=core
local order_=cont.m.get_characterOrder if type(order_)=="function" then order_=order_() end
local oldcore=cont.m.get_characterCore cont.m.get_characterCore=function() return core end cont.m.get_floatingScrapController=obj("scrap",{endLifting=note("drop")})
order_.m.requestMercenariesAgility=note("speed") status.m.get_electroDashLevel=function() return dash end status.m.set_pl4000Mode=function(m) mode=m note("mode")(m._n) end status.m.get_pl4000Mode=function() return mode end
local function switch(m) return hooks.changeMode[1]({0,503,m}) end local function timer(id) return hooks.getTotalMilliseconds[1]({0,0,id,1}) end
load("Blank/trainer_heisenberg_c02_tps/x",H) ERR=nil said2()
eq(switch(502),"skip","field on without the manager") eq(said2(),"field field true true, mode magnet, speed 3","shown, on, and slower")
eq(switch(501),"skip","field off") eq(said2(),"drop, field field false false, mode normal, speed 5","scrap dropped, hidden, off, normal speed")
dash=2 eq(hooks.notifyRefreshElectroDashLevel[1]({0,0}),"skip","Electro-static Shuffle too") eq(said2(),"speed 7","faster") switch(502) eq(said2(),"field field true true, mode magnet, speed 3","but not with the field on") hooks.notifyRefreshElectroDashLevel[1]({0,0}) eq(said2(),"speed 3","nor when turned on then")
eq(timer(0x9C454084),"skip","its statistics timer is not asked for") eq(timer(5),nil,"other timers are") eq(ERR,nil,"no errors with the field")
manager=obj("manager",{get_Valid=true}) eq(switch(501),nil,"The Mercenaries does it itself") eq(timer(0x9C454084),nil,"with its timer") eq(said2(),"","untouched") manager=nil
load("Level/c02_Player/x",E) eq(switch(502),nil,"nothing for Ethan") eq(said2(),"","nothing at all") cont.m.get_characterCore=oldcore cont.m.get_floatingScrapController=nil sdk.find_type_definition=fd2 end
-- the flashbang's own effect crashes the game for our characters, so they get a copy, and Ethan his own
do local id=1839283402 local res="own" local crs=sdk.create_resource
local function holder(n) local h=obj(n) h.add_ref=function() return h end return h end
local own,copy=holder("own"),holder("copy") res=own
sdk.create_resource=function(t,f) if t~="via.effect.EffectResource" then return crs(t,f) end if NOFLASH then return nil end assert(f=="vfx/editor/trainer/trainer_flash.efx") local r r={add_ref=function() return r end,create_holder=function() return copy end} return r end
local element=obj("el",{getResourcesCount=1,getResources=function() return res end,setResources=function(_,h) res=h end})
ptr[901]=obj("bomb",{get_createOwnerId=function() return id end}) ptr[902]=obj("expert",{},{DataList=list{obj("data",{},{Elements=list{element}})}})
local function throw() hooks.callExplodeEff[1]({0,901}) local r=hooks.playEffect[1]({0,902}) hooks.callExplodeEff[2](0) return r end
cbs.on_script_reset() CFG=saved cbs={} dofile(SCRIPT) NOFLASH=true load("Blank/trainer_heisenberg_c02_tps/x",H) eq(throw(),"skip","no copy: no effect instead of a crash") eq(res,own,"data untouched") NOFLASH=nil ERR=nil
load("Level/c02_Player/x",E) load("Blank/trainer_mercchris_c02/x",C)
eq(throw(),nil,"with the copy it plays") eq(res,copy,"the copy, not the original") eq(ERR,nil,"no errors with the copy") res=copy
res=own id=1 eq(throw(),nil,"other bombs play") eq(res,own,"with their own effect") id=1839283402 throw() eq(res,copy,"ours again")
ERR=nil load("Level/c02_Player/x",E) id=1131327709 eq(throw(),nil,"Ethan's plays") eq(res,own,"with his own effect") eq(ERR,nil,"without errors") sdk.create_resource=crs end
-- one blast breaks dozens of windows: only a few may throw glass, or the game runs out of memory for it
do local mt mt={__sub=function(a,b) return setmetatable({x=a.x-b.x},mt) end,__index={length=function(v) return math.abs(v.x) end}} local function at_x(x) return obj("tr",{get_Position=setmetatable({x=x},mt)}) end
local oldtr=go.m.get_Transform local where=0 ptr[903]=obj("window",{get_GameObject=obj("wgo",{get_Transform=function() return at_x(where) end})})
local function burst(n,x) where=x local shown=0 for _=1,n do if hooks.playElement[1]({0,903})~="skip" then shown=shown+1 end end return shown end
load("Blank/trainer_heisenberg_c02_tps/x",H) go.m.get_Transform=function() return at_x(0) end ERR=nil
at=at+10 eq(burst(40,5),3,"nearby: a few of forty") eq(burst(5,5),0,"no more right after") at=at+4 eq(burst(1,5),1,"later there is room again")
at=at+4 eq(burst(40,50),1,"far away: hardly any") eq(burst(40,5),2,"which leaves room for the near ones") eq(ERR,nil,"no errors")
at=at+4 go.m.get_Transform=function() error("boom") end eq(burst(1,5),0,"left out if it cannot tell") ERR=nil go.m.get_Transform=oldtr
load("Level/c02_Player/x",E) eq(burst(40,5),40,"nothing changes for Ethan") end
do
-- while loading, the player's components are not a list yet
local comps=go.m.get_Components go.m.get_Components=function() return {} end PL=false tick() PL=true tick() eq(ERR,nil,"unfinished player: no error") go.m.get_Components=comps tick()
end
full=true bag={} made={} load("Blank/trainer_mercchris_c02/x",C) step() step() eq(#made>=2,true,"keeps trying when the inventory is full") full=false step() eq(bag[FISTS],1,"until there is room")
char(1) S["app.ItemSpecification"],S["app.InventoryManager"]=oldspecs,oldim gm.m["register(app.ItemIconData)"]=nil gm.m.get_GameObject=nil sdk.create_resource=function(t) assert(t=="via.effect.EffectResource") local r r={add_ref=function() return r end,create_holder=function() return r end} return r end sdk.create_userdata=cu os.clock=clock load("Level/c02_Player/x",E) end
-- the uninjured parts come back whatever hides them
local function body(off) local m m={off=off,o=obj("mesh",{getPartsEnable=function(i) return not m.off[i] end,setPartsEnable=function(i,v) m.off[i]=not v or nil m.sets=(m.sets or 0)+1 end})} return m end
local function hidden(m) local t={} for i=0,7 do if m.off[i] then t[#t+1]=i end end return table.concat(t," ") end
local arm,shadow,upper,lower=body{[0]=true,[2]=true,[3]=true},body{[0]=true,[2]=true,[3]=true},body{[3]=true,[5]=true},body{[3]=true}
local f={LArmMesh=arm.o,LArmShadowMesh=shadow.o,UpperBodyMesh=upper.o,LowerBodyMesh=lower.o,IsAimSniperRifle=false}
local mesh=obj("mesh controller",{},f) local known=true mesh.get_type_definition=function() return {get_field=function(_,n) return known and f[n] end} end cont.m.get_playerMeshController=mesh
load("Blank/trainer_mercchris_c02/x",C) cbs.on_application_entry()
eq(hidden(arm),"3 4","left hand is back") eq(hidden(shadow),"3 4","and its shadow") eq(hidden(upper),"3 4 6","right arm, and his jacket is left alone") eq(hidden(lower),"4 5 6","legs")
local sets=arm.sets cbs.on_application_entry() eq(arm.sets,sets,"nothing to do the next time")
arm.off={[0]=true} cbs.on_application_entry() eq(hidden(arm),"3 4","back again after something else hides it")
f.IsAimSniperRifle=true arm.off={[0]=true} cbs.on_application_entry() eq(hidden(arm),"0","the scope hides the arm") f.IsAimSniperRifle=false
load("Level/c02_Player/x",E) cbs.on_application_entry() eq(hidden(arm),"0","Ethan keeps his injuries")
known=false load("Blank/trainer_dimitrescu_c02/x",H) cbs.on_application_entry() eq(hidden(arm),"0","a character without these meshes is left alone")
cont.m.get_playerMeshController=nil
eq(ERR,nil,"no errors with names") go.m.get_Components=comps go.m.get_Folder=nil sdk.to_ptr=toptr PL=false tick() PL=true tick() end
-- Mercenaries Chris cannot use a healing item or zoom. He gets Ethan's commands for it.
do local toptr,where,fd,cu=sdk.to_ptr,nil,sdk.find_type_definition,sdk.create_userdata sdk.to_ptr=function(v) return v end
go.m.get_Folder=obj("folder",{get_Path=function() return where end})
local ID={JubAttackTriggr=77,QuickUseItem=88,Guard=66,SniperZoom=44,Reload=33} sdk.find_type_definition=function(t) if t~="app.Input.InputUpdater" then return fd(t) end return {get_method=function(_,m) if m~="inputNameToId" then return fd(t):get_method(m) end return {call=function(_,_,n) return ID[n] end} end} end
local groups,given,ready local function command(n) local o=obj("command",{},{Names=list{n}}) o.name=n return o end
local content={} local file=obj("file",{},{InputList=list(content)}) file.add_ref=function(x) return x end
sdk.create_userdata=function(t,f) assert(t=="app.Input.InputUserData" and f:find("PlayerCommand.user",1,true)) return file end
local function group(on) return obj("group",{},{IsRequested=on}) end
cont.m.get_inputUpdater=obj("updater",{getInputInfoGroup=function(id) return ready and groups[id] or nil end,registerCommand=function(c,n) given[#given+1]=c.name groups[ID[c.name]]=group(true) end})
local function asked(id) st={} hooks.isRequested[1]{0,0,id,false} return hooks.isRequested[2](1) end
local function spawn(path) where=path groups={[77]=group(true),[33]=group(false)} given={} PL=false tick() PL=true tick() end
spawn("Blank/trainer_mercchris_c02/pl") eq(#given,0,"not before his buttons are set up") ready=true tick() eq(#given,0,"nor before the file has loaded") for i,n in ipairs{"QuickUseItem","QuickUseItem","Guard","SniperZoom","Reload"} do content[i]=command(n) end tick()
eq(table.concat(given," "),"QuickUseItem QuickUseItem SniperZoom","he gets healing and zoom, keyboard and controller, and no block") tick() eq(#given,3,"only once")
HAVE=true tick() eq(asked(77),0,"hurt with a med: the shared controller button heals") eq(asked(88),1,"the heal button works") eq(asked(33),1,"other buttons unchanged")
groups[88]:set_field("IsRequested",false) eq(asked(77),1,"the hook's own key still punches when hurt") groups[88]:set_field("IsRequested",true)
HAVE=false tick() eq(asked(77),1,"no med: he punches") HAVE=true pd.m.get_health=100.0 tick() eq(asked(77),1,"not hurt: he punches") pd.m.get_health=50.0
cbs.on_script_reset() CFG=saved cbs={} dofile(SCRIPT) given={} tick() eq(#given,0,"no second set after a script reset")
for _,path in ipairs{"Blank/trainer_chris_c02/pl","Mercenaries/pl"} do spawn(path) eq(#given,0,"buttons left alone: "..path) eq(asked(77),1,"and nothing held back") end
eq(ERR,nil,"no errors with the heal button") HAVE=false go.m.get_Folder=nil cont.m.get_inputUpdater=nil sdk.to_ptr=toptr sdk.find_type_definition=fd sdk.create_userdata=cu end
-- The Mercenaries' abilities in the story.
do local fd,ci,cu,log_,mode=sdk.find_type_definition,sdk.create_instance,sdk.create_userdata,{},nil
local kind,early="app.PlayerStatusFPS",false local std=status.get_type_definition status.get_type_definition=function() return {is_a=function(_,t) return t==kind end} end
sdk.find_type_definition=function(t) if t=="app.PlayerUtility" then return {get_method=function() return {call=function() return not early and status or nil end} end} end
 if t=="app.MercenariesUtility" then return {get_method=function(_,m) return {call=function() return m=="get_CacheAbilityManager" and mode or nil end} end} end return fd(t) end
local function element(name,base,m) for _,n in ipairs{"onDestroy","startImmediately","set_isActive"} do m[n]=function() log_[#log_+1]=name.." "..n end end
 local o=obj(name,m) o.get_type_definition=function() return {is_a=function(_,t) return t==base end} end o.add_ref=function(x) return x end return o end
local GOT local MADE={[3966818920]=function() return {element("knife","app.DamageAdjustAbilityElement",{adjustDamage=function(i,d) GOT={i,d} return 5.0 end})} end,
 [2188279462]=function() return {element("pistol","app.DamageAdjustAbilityElement",{adjustDamage=function() return 1.5 end})} end,
 [2104675100]=function() return {element("thick","app.PlayerDamageAdjustAbilityElement",{adjustPlayerDamage=function() return 0.75 end})} end,
 [2355803760]=function() return {element("gourmet","app.OnDeadAbilityElement",{startAbilityOnEnemyDead=function(r) assert(r==RECORD) log_[#log_+1]="kill" end})} end,
 [1660066251]=function() return {element("adrenaline","app.OnDamageAbilityElement",{startAbilityOnEnemyDamage=function(r) assert(r==RECORD) log_[#log_+1]="hurt" end})} end,
 [166129363]=function() return {element("punch","app.ImmediatelyAbilityElement",{})} end}
local content={} local file=obj("abilities",{},{abilityDatas=list(content)}) file.add_ref=function(x) return x end sdk.create_userdata=function(t,f) if t:find("Item") then local o=obj(t,{optimize=function() end},setmetatable({},{__index=function() return list(ITEM_FILES) end})) o.add_ref=function(x) return x end return o end assert(t=="app.AbilityParamUserData" and f:find("GEAbilityParamUserData.user",1,true)) return file end
sdk.create_instance=function(t,plain) assert(plain==true,"no constructor") local o
 if t=="app.MercenariesAbilityParamContainer" then o=obj("container",{findAbilityData=function(h) return MADE[h] and h or nil end},{Data=false}) elseif t=="app.GEAbilityBuilder" then o=obj("builder",{createElementList=function(h,c) assert(c:get_field("Data")==file) return list(MADE[h]()) end}) else error(t) end
 o.add_ref=function(x) return x end return o end
local function said() local r=table.concat(log_,", ") log_={} return r end
for _,k in ipairs{"god_mode","one_hit_kill"} do saved[k]=false end saved.damage_mult=1.0 saved.character=1 CFG=saved cbs.on_script_reset() cbs={} dofile(SCRIPT) early=true PL=false tick() PL=true tick()
eq(hit(ed,10.0),10.0,"no abilities, normal damage")
set("Blade Master",true) tick() eq(hit(ed,10.0),10.0,"nothing before the game knows the player") early=false tick() eq(hit(ed,10.0),10.0,"nothing while the file is loading") content[1]=1 tick()
eq(hit(ed,10.0),50.0,"Blade Master on an enemy") eq(GOT[2],10.0,"the effect gets the hit's damage") eq(hit(pd,10.0),10.0,"but not on the player")
set("Pistol Master",true) tick() eq(hit(ed,10.0),75.0,"abilities multiply") set("Thick Skinned",true) tick() eq(hit(pd,10.0),7.5,"Thick Skinned on the player")
set("One-hit kills",true) eq(hit(ed,10.0),1000000.0,"one-hit kills still win") set("One-hit kills",false) said()
set("Gruesome Gourmet",true) set("Adrenaline",true) tick() ed.m.get_isDead=false hit(ed,10.0) eq(said(),"hurt","an enemy hit") ed.m.get_isDead=true hit(ed,10.0) eq(said(),"hurt, kill","an enemy killed")
hit(pd,10.0) eq(said(),"","nothing when the player is hit") set("Ignore hits",true) eq(hit(pd,10.0),nil,"ignored hits leave no record") set("Ignore hits",false) said()
set("Blade Master",false) tick() eq(hit(ed,10.0),15.0,"Blade Master off again") eq(said():find("knife onDestroy",1,true)~=nil,true,"and ended")
-- A character's own abilities
saved.character=3 saved.ability_energized_punch=true CFG=saved cbs.on_script_reset() said() cbs={} dofile(SCRIPT) tick() eq(said(),"","Chris's ability does nothing for Ethan")
kind="app.PlayerStatusPl2001" PL=false tick() PL=true tick() eq(said(),"punch set_isActive, punch startImmediately","it starts for Mercenaries Chris") tick() eq(said(),"","once")
PL=false tick() PL=true tick() eq(said(),"punch set_isActive, punch startImmediately","again for the next player object") local FULL=nil
local gauge=obj("gauge",{addGaugeValue=function(v) FULL=v end},{IsUsingGauge=false,MaxGaugeUpperLimit=1000.0,CurrentGaugeValue=20.0}) status.m.get_gaugeSystem=gauge tick() eq(FULL,nil,"the gauge is left alone") set("Onslaught always ready",true) tick() eq(FULL,1000.0,"Onslaught gauge filled")
FULL=nil gauge:set_field("IsUsingGauge",true) tick() eq(FULL,nil,"not while Onslaught runs") cbs.on_script_reset() eq(said():find("punch onDestroy",1,true)~=nil,true,"ended by a script reset")
mode=obj("manager",{get_Valid=true}) CFG=saved cbs={} dofile(SCRIPT) PL=false tick() PL=true tick() eq(said(),"","not in The Mercenaries, which has its own") eq(hit(ed,10.0),10.0,"no extra damage there either") mode=nil
eq(ERR,nil,"no errors with abilities") MADE[3966818920]=function() return {element("bad","app.DamageAdjustAbilityElement",{adjustDamage=function() error("boom") end})} end
PL=false tick() PL=true set("Blade Master",true) tick() eq(hit(ed,10.0),10.0,"a failing ability changes nothing") eq(ERR~=nil,true,"and is reported") ERR=nil hit(ed,10.0) tick() eq(ERR,nil,"once, then abilities stay off") ui() eq(ERR,nil,"the page says so")
for k in pairs(saved) do if k:find("^ability_") then saved[k]=false end end saved.onslaught_ready=false saved.character=1 CFG=saved cbs.on_script_reset() cbs={} dofile(SCRIPT)
status.get_type_definition=std status.m.get_gaugeSystem=nil sdk.find_type_definition=fd sdk.create_instance=ci sdk.create_userdata=cu PL=false tick() PL=true tick() end
-- Story Chris has no upgrade levels, asking about them throws.
LEVELS=0 ERR=nil for _=1,60 do tick() end ui() eq(ERR,nil,"no upgrade levels, no error") LEVELS=3
-- While loading, the game can hand out a player that is already destroyed.
ERR=nil PL=true GOVALID=false HEAL=nil tick() click("Heal") eq(ERR,nil,"destroyed player: no error") eq(HEAL,nil,"destroyed player: ignored")
GOVALID=nil tick() click("Heal") eq(HEAL,100.0,"player found again after loading")
do -- languages
  local clock,late=os.clock,1e6 os.clock=function() late=late+1 return late end
  local seen,button,line={},imgui.button,imgui.text_colored
  imgui.button=function(l) seen[l]=true return button(l:match("[^#]+##nav$") or l) end
  imgui.text_colored=function(s,c) assert(utf8.len(s),"line broken inside a character: "..s) return line(s,c) end
  local function shown(l) tick() seen={} ui() return seen[l]==true end
  LANGUAGE=1 eq(shown("Heal"),true,"language: English") LANGUAGE=13 eq(shown("恢复生命值##Heal"),true,"language: follows the game") eq(seen["Heal"],nil,"language: no English left")
  local font,depth=nil,0
  imgui.load_font,imgui.get_default_font_size=function(file) font=file return 7 end,function() return 16 end
  imgui.push_font,imgui.pop_font=function() depth=depth+1 end,function() depth=depth-1 end
  LANGUAGE=21 eq(shown("ﺔﺤﺼﻟﺍ ﺓﺩﺎﻌﺘﺳﺍ##Heal"),true,"Arabic: joined, and from right to left") eq(font,"re8_trainer_arabic.ttf","Arabic: its font")
  LANGUAGE=26 eq(shown("รักษา##Heal"),true,"Thai") eq(font,"re8_trainer_thai.ttf","Thai: its font") eq(depth,0,"font taken back")
  LANGUAGE=99 eq(shown("Heal"),true,"language: English for one without a translation") LANGUAGE=12 imgui.button,imgui.text_colored,os.clock=button,line,clock
end
cbs.on_script_reset() eq(ERR,nil,"no errors logged")
