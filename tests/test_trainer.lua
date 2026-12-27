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
inv=obj("inv",{get_money=100,get_items=items,addMoney=function(n) MONEY=n end,findItems=function() return FOUND end})
pd=obj("pd",{get_health=50.0,get_maxHealth=100.0,recoveryHealthAll=function(n) HEAL=n end})
ed=obj("ed"); order=obj("order",{setMoveSpeedRate=function(n) SPEED=n end}); status=obj("status",{get_isInShop=function() return SHOP end})
cont=obj("cont",{get_damageController=pd,get_characterOrder=order,get_characterStatus=status,get_inventory=inv})
upd=obj("upd",{get_playerContainer=cont},{isa="app.PlayerUpdaterBase"})
tr=obj("tr",{get_Position="POS",set_Position=function(p) POS=p end}); cc=obj("cc",{warp=function() WARP=true end})
go=obj("go",{get_Components={get_elements=function() return {obj("x"),upd} end},get_Transform=tr,["getComponent(System.Type)"]=cc})
ego=obj("ego",{set_TimeScale=function(n) ETS=n end})
en=obj("en",{getReferenceContainer=obj("rc",{get_damageController=ed}),get_GameObject=ego})
S={["app.PropsManager"]=obj("pm",{get_Player=function() return PL and go end}),["app.EnemyManager"]=obj("em",{},{EnemyList=list{en}}),
 ["app.CPManager"]=obj("cp",{get_cpPoint=9,addCP=function(n) CP=n end}),["app.InventoryManager"]=obj("im",{createAndAddItem=function(a,b) ADD={a,b} return {} end})}
READY=false HAVE=false
inv.m.hasItem=function() return HAVE end
S["app.InventoryManager"].m.createAndAddItem=function(...) ADD={...} if NOROOM~=true and ADD[1]<100 then HAVE=true end return {} end
prefab=obj("prefab",{get_Ready=function() return READY end,set_Standby=function() STANDBY=true end})
local function spec(id,cat,max,name,gun,dummy) return obj("spec",{get_itemID=id,get_isDummy=dummy or false,categoryOf=obj("c",{get_hash=cat}),get_basic=obj("b",{get_maxStackSize=max,get_nameMessageID=name}),
 get_weapon=obj("w",{get_IsGunSpec=gun,get_includableItems=gun and list{obj("inc",{get_itemID=77,get_maxIncludeStackSize=8})} or nil})}) end
S["app.ItemSpecification"]=obj("is",{findPrefab=function(id) if id~=14 then return prefab end end,get_itemSpecsList=list{obj("d",{},{SpecUnits=list{
 spec(10,778879675,1,"Zed",true),spec(11,778879675,1,"Axe",false),spec(12,1053957234,1,"Ammo",false),spec(13,4025304392,5,"Bomb",false),spec(14,778879675,1,"NoPrefab",true),spec(15,778879675,1,"Zed",true),spec(16,778879675,1,"",false),spec(17,778879675,1,"Dummy",true,true),spec(10,778879675,1,"Zed",true)}})}})
scene=obj("scene",{set_TimeScale=function(n) TS=n end})
gun=obj("gun",{get_isPlayerEquip=true,get_work=work})
sdk={get_managed_singleton=function(n) return S[n] end,typeof=function(n) return n end,to_ptr=function(x) return x end,to_int64=function(x) return x end,
 to_float=function(x) return x end,float_to_ptr=function(x) return x end,to_managed_object=function(a) return ptr[a] end,
 find_type_definition=function(t) return {get_method=function(_,m) return {t=t,m=m,call=function(_,_,a2) if t=="via.gui.message" then return a2 end return scene end} end,
  get_fields=function() return {{get_name=function() return "it99_x" end,is_static=function() return true end,get_data=function() return 1 end}} end} end,
 hook=function(m,a,b) hooks[m.m]={a,b} if m.m=="shoot" then SHOOTS=(SHOOTS or 0)+1 end end}
local st; thread={get_hook_storage=function() return st end}
function fire(m,args,orig) st={}; hooks[m][1](args); local r=hooks[m][2](orig(args)); return r end
json={load_file=function() return CFG end,dump_file=function(_,c) saved=c end}
log={error=function(m) ERR=m end}
reframework={get_game_name=function() return "re8" end,is_drawing_ui=function() return DRAW end,is_key_down=function(_,k) return KEYS[k]==true end,
 get_first_key_down=function() for k in pairs(KEYS) do return k end end}
re=setmetatable({},{__index=function(_,n) return function(a,b) cbs[n]=b or a end end})
imgui=setmetatable({tree_node=function() return true end,button=function(l) return CLICK[l] end,checkbox=function(l,v) assert(type(v)=="boolean",l) if CHECK[l]~=nil then return true,CHECK[l] end return false,v end,
 slider_float=function(l,v) return false,v end,slider_int=function(l,v) return false,v end,combo=function(l,v,t) if l=="Weapon" then LABELS=t if PICK then return true,PICK end end return false,v end,drag_int=function(l,v) return false,v end,text=function(s) assert(type(s)=="string") end},{__index=function() return function() end end})
dofile(SCRIPT)
local T=0; os.clock=function() T=T+1 return T end
tick=function() cbs.on_pre_application_entry() end; ui=function() cbs.on_draw_ui() end; frame=function() cbs.on_frame() end
local function set(l,v) CHECK={[l]=v} ui() CHECK={} end
local function click(l) CLICK={[l]=true} ui() CLICK={} tick() end
local function tap(k) KEYS={[k]=true} frame() frame() KEYS={} frame() end
local function eq(a,b,w) if a~=b then error(w..": got "..tostring(a).." want "..tostring(b),2) end print("ok  "..w) end
tick() ui() eq(ERR,nil,"no player: no errors"); PL=true tick() ui()
local r=function(v) return function() return v end end
eq(fire("canSubHealth",{0,pd.addr},r(1)),1,"god off"); set("God mode",true)
eq(fire("canSubHealth",{0,pd.addr},r(1)),0,"god on player"); eq(fire("canDie",{0,pd.addr},r(1)),0,"god no death"); eq(fire("canSubHealth",{0,ed.addr},r(1)),1,"enemy still damaged")
eq(fire("canDamage",{0,pd.addr},r(1)),1,"hits register unless ignored")
eq(fire("calcDamage",{0,ed.addr},r(10.0)),10.0,"dmg normal"); set("One-hit kills",true)
eq(fire("calcDamage",{0,ed.addr},r(10.0)),1000000.0,"one hit"); eq(fire("calcDamage",{0,pd.addr},r(10.0)),10.0,"player dmg unscaled"); eq(fire("calcDamage",{0,ed.addr},r(0.0)),0.0,"zero stays zero")
local exp=function() W.inc=W.inc-1 return 1 end
fire("expendBullet",{0,gun.addr},exp) eq(W.inc,6,"mag consumed off"); set("No reload (magazine never empties)",true)
eq(fire("expendBullet",{0,gun.addr},exp),1,"ret kept") eq(W.inc,6,"mag refunded"); eq(fire("get_isLoadNumInfinity",{0,gun.addr},r(0)),1,"inf flag")
local R1,R2="reduceItem(app.ItemCore.InstanceWork, System.Int32, System.Boolean)","reduceItem(System.UInt32, System.Int32, System.Boolean, System.Boolean)"
local n=function(a) return a[4] end
eq(fire(R1,{0,inv.addr,work.addr,3},n),3,"reduce off"); set("Unlimited items and reserve ammo",true)
eq(fire(R1,{0,inv.addr,work.addr,3},n),0,"reduce->0"); eq(fire(R1,{0,inv.addr,key.addr,1},n),1,"key item consumed")
eq(fire(R2,{0,inv.addr,55,2},n),0,"reduce by id->0"); FOUND=list{} eq(fire(R2,{0,inv.addr,55,2},n),2,"unknown id untouched")
SHOP=true eq(fire(R1,{0,inv.addr,work.addr,3},n),3,"shop untouched") SHOP=false
click("Heal") eq(HEAL,100.0,"heal"); click("Save position") click("Load position") eq(POS,"POS","pos") eq(WARP,true,"warp")
click("+1000##lei") eq(MONEY,1000,"lei") click("+10000##cp") eq(CP,10000,"cp") click("Add item") eq(ADD[2],10,"add item")
tap(0x61) eq(saved.god_mode,false,"hotkey toggles once"); tap(0x65) tick() eq(ETS,0.0,"freeze") tap(0x65) tick() eq(ETS,1.0,"unfreeze")
saved.game_speed=0.5 saved.move_speed=2.0 tick() eq(TS,0.5,"slow") eq(SPEED,2.0,"fast") saved.game_speed=1.0 saved.move_speed=1.0 tick() eq(TS,1.0,"restored") eq(SPEED,1.0,"restored speed") TS=nil tick() eq(TS,nil,"time scale left alone at 1x")
CLICK={["Rebind##heal"]=true} ui() CLICK={} KEYS={[0x70]=true} frame() eq(saved.keys.heal,0x70,"rebind") KEYS={} frame()
ADD=nil tick() ui()
eq(table.concat(LABELS,"|"),"Axe|Item 00000010|Zed [Item 0000000A]|Zed [Item 0000000F]","weapon list filtered, sorted, labelled")
PICK=3 click("Add weapon") eq(STANDBY,true,"asks prefab to load") eq(ADD,nil,"not created while loading")
READY=true tick() eq(table.concat(ADD,","),"10,1,77,8","gun added with full magazine")
ADD=nil click("Add weapon") eq(ADD,nil,"duplicate refused")
HAVE=false PICK=1 click("Add weapon") eq(table.concat(ADD,","),"11,1,0,0","melee added without ammo")
HAVE=false READY=false ADD=nil click("Add weapon") for _=1,10 do tick() end READY=true tick() eq(ADD,nil,"gives up after timeout")

LV={0,0,2,1} local works={} for i=1,4 do works[i]=obj("lv",{get_customizedLevel=function() return LV[i] end,set_customizedLevel=function(n) LV[i]=n end}) end
local function units(n) local t={} for i=1,n do t[i]=obj("u") end return obj("cu",{get_units=list(t)}) end
MADE=0 GW={inc=30} FULL=30
gwork=obj("gwork",{get_isHidden=false,get_itemID=10,get_stackSize=1,get_itemCategoryHash=778879675,get_customParameterWork=list(works),getMaxIncludeStackSize=function() return FULL end,
 get_includeStackSize=function() return GW.inc end,set_includeStackSize=function(n) GW.inc=n end})
gitem=obj("gitem",{get_work=gwork,makeCustomParameter=function() MADE=MADE+1 end,get_spec=obj("gs",{get_basic=obj("gb",{get_nameMessageID="LEMI"}),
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
local G={RecoilXAngle=2.0,RecoilYAngle=3.0,Radius=0.5,DiffusionRadius=0.25}
local gs=obj("gunspec",{},G) gun.m.get_spec=obj("sp",{get_weapon=obj("wp",{get_gun=gs})})
local pg=obj("pg",{get_weaponGun=gun}) local cur=function() return G.RecoilXAngle..","..G.RecoilYAngle..","..G.Radius..","..G.DiffusionRadius end
local seen local shot=function() seen=cur() return 0 end
eq(SHOOTS,6,"all six player gun classes hooked")
fire("shoot",{0,pg.addr},shot) eq(seen,"2.0,3.0,0.5,0.25","shot unchanged when off")
set("No recoil",true) fire("shoot",{0,pg.addr},shot) eq(seen,"0.0,0.0,0.5,0.25","recoil removed during shot") eq(cur(),"2.0,3.0,0.5,0.25","recoil restored after")
set("No recoil",false) set("No spread",true) fire("shoot",{0,pg.addr},shot) eq(seen,"2.0,3.0,0.0,0.0001","spread removed during shot") eq(cur(),"2.0,3.0,0.5,0.25","spread restored after")
gun.m.get_isPlayerEquip=false set("No reload (magazine never empties)",true) eq(fire("get_isLoadNumInfinity",{0,gun.addr},r(0)),0,"other people's guns not infinite")
gun.m.get_isPlayerEquip=true eq(fire("get_isLoadNumInfinity",{0,gun.addr},r(0)),1,"player's gun infinite")
cbs.on_script_reset() eq(ERR,nil,"no errors logged")
