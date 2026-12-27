// Runs the real entrypoint with mocked services. This does not test Roblox rendering or input delivery.
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';
const { LuauState } = await import(pathToFileURL(process.argv[2]).href);
const source = fs.readFileSync(new URL('../projects/infinity-universe/InfinityUniverse.lua', import.meta.url), 'utf8');
const fixture = `
local savedEnv, tabs, links, created = {}, {}, {}, {}
local nativeTypeof = typeof
local function typeof(v) return type(v)=="table" and v.__type or nativeTypeof(v) end
local function vector(x,y)
 return setmetatable({X=x,Y=y}, {
  __sub=function(a,b) return vector(a.X-b.X,a.Y-b.Y) end,
  __index=function(a,k) if k=="Magnitude" then return math.sqrt(a.X*a.X+a.Y*a.Y) end end
 })
end
Vector2={new=vector}
workspace={CurrentCamera={ViewportSize=vector(1920,1080)}}
local function dim(s,o) return {Scale=s,Offset=o} end
UDim2={
 new=function(x,ox,y,oy) return {X=dim(x,ox),Y=dim(y,oy)} end,
 fromOffset=function(x,y) return {X=dim(0,x),Y=dim(0,y)} end
}
Color3={fromRGB=function(r,g,b) return {__type="Color3",r=r,g=g,b=b} end}
Enum={KeyCode={RightShift=1},UserInputType={MouseButton1=1,MouseButton2=2,Touch=3,MouseMovement=4}}
task={defer=function(fn) fn() end}
local function signal()
 local s={listeners={}}
 function s:Connect(fn)
  local c={Connected=true,fn=fn}
  function c:Disconnect() self.Connected=false end
  table.insert(self.listeners,c) table.insert(links,c) return c
 end
 function s:Fire(...)
  for _,c in ipairs(self.listeners) do if c.Connected then c.fn(...) end end
 end
 return s
end
local input={InputBegan=signal(),InputChanged=signal(),InputEnded=signal(),WindowFocusReleased=signal()}
local player={CharacterRemoving=signal()}
local services={Players={LocalPlayer=player},RunService={Heartbeat=signal()},UserInputService=input}
function getgenv() return savedEnv end
local function fakeGui()
 return {Visible=true,Parent={},AbsolutePosition=vector(-500,-500),AbsoluteSize=vector(1,1),Interactable=true,
  IsA=function(_,kind) return kind=="GuiObject" end}
end
local main=fakeGui()
main.AbsolutePosition=vector(100,100) main.AbsoluteSize=vector(480,320)
main.Size=UDim2.fromOffset(480,320) main.Position=UDim2.new(.5,0,.5,0)
function main:FindFirstChild() return nil end
function main:GetDescendants() return {} end
Instance={new=function() local o=fakeGui() table.insert(created,o) return o end}
local destroyed=0
local win={UIElements={Main=main},Size=main.Size,Position=main.Position,Closed=false}
function win:OnDestroy(fn) self.onDestroy=fn end
function win:Destroy() self.Destroyed=true destroyed+=1 self.onDestroy() end
function win:SetSize(v) self.Size=v main.Size=v end
function win:SetUIScale(v) self.scale=v end
function win:SetBackgroundTransparency(v) self.transparency=v end
function win:SetToTheCenter() main.Position=UDim2.new(.5,0,.5,0) end
local function widget(kind,c)
 local w={config=c,Value=c.Value,UIElements={}}
 if kind=="Slider" then w.UIElements.SliderContainer=fakeGui() w.UIElements.SliderContainer.Parent=main end
 function w:Set(v) self.Value=v if self.config.Callback then self.config.Callback(v) end end
 function w:Select(v) self.Value=v end
 return w
end
function win:Tab(c)
 local t={Title=c.Title,widgets={}}
 for _,kind in ipairs({"Toggle","Slider","Input","Button","Paragraph","Dropdown","Colorpicker"}) do
  t[kind]=function(self,config)
   local w=widget(kind,config) self.widgets[config.Title]=w return w
  end
 end
 table.insert(tabs,t) return t
end
TEST_WIND={CreateWindow=function(_,c) win.config=c return win end,Notify=function() end,
 themes={Dark={Name="Dark"},Light={Name="Light"}}}
function TEST_WIND:GetThemes() return self.themes end
function TEST_WIND:AddTheme(t) self.themes[t.Name]=t end
function TEST_WIND:SetTheme(t) self.current=t end
function loadstring(_) return function() return TEST_WIND end end
game={GetService=function(_,k) return services[k] end,HttpGet=function() return "return TEST_WIND" end}
`;
const tests = `
local app=savedEnv.InfinityUniverse
assert(#tabs==3 and tabs[2].Title=="Кастомизация" and tabs[3].Title=="Настройки" and win.config.Author=="@BudanovPrime")
assert(win.config.Size.X.Offset==480 and win.config.Size.Y.Offset==320)
assert(tabs[1].widgets["Полёт"].config.Desc==nil and tabs[1].widgets["Точная скорость"].config.Desc==nil)
assert(tabs[2].widgets["Сбросить настройки"]==nil and tabs[3].widgets["Выгрузить скрипт"]~=nil)
local toggle=tabs[1].widgets["Полёт"]
local inputBox=tabs[1].widgets["Точная скорость"]
local slider=tabs[1].widgets["Скорость"]
toggle:Set(true) inputBox:Set("1200")
assert(app.enabled and app.speed==1200)
app.Reset()
assert(not app.enabled and app.speed==60 and toggle.Value==false and slider.Value==60 and inputBox.Value=="60")
local settings=tabs[2].widgets
settings["Тема"].config.Callback("Океан")
assert(TEST_WIND.current=="InfinityUniverseCustom")
settings["Масштаб интерфейса"]:Set(115) assert(win.scale==1.15)
settings["Прозрачность фона"]:Set(30) assert(win.transparency==0.3)
settings["Ширина окна"]:Set(650) assert(win.Size.X.Offset==650)
settings["Сбросить оформление"].config.Callback()
assert(win.scale==1 and win.transparency==0 and win.Size.X.Offset==480 and win.Size.Y.Offset==320)
local function event(kind,x,y) return {UserInputType=kind,Position=vector(x,y)} end
input.InputBegan:Fire(event(2,300,250))
input.InputChanged:Fire(event(4,340,270))
assert(main.Position.X.Offset==40 and main.Position.Y.Offset==20)
input.InputEnded:Fire(event(2,340,270))
slider.UIElements.SliderContainer.AbsolutePosition=vector(200,200)
slider.UIElements.SliderContainer.AbsoluteSize=vector(80,30)
input.InputBegan:Fire(event(1,220,210))
input.InputChanged:Fire(event(4,250,230))
assert(main.Position.X.Offset==40 and main.Position.Y.Offset==20)
input.InputEnded:Fire(event(1,250,230))
created[2].AbsolutePosition=vector(550,390) created[2].AbsoluteSize=vector(30,30)
input.InputBegan:Fire(event(1,565,405))
input.InputChanged:Fire(event(4,645,465))
assert(win.Size.X.Offset==560 and win.Size.Y.Offset==380)
input.InputEnded:Fire(event(1,645,465))
assert(settings["Ширина окна"].Value==560 and settings["Высота окна"].Value==380)
tabs[3].widgets["Выгрузить скрипт"].config.Callback()
assert(not app.alive and not app.enabled and savedEnv.InfinityUniverse==nil and destroyed==1)
for _,c in ipairs(links) do assert(not c.Connected) end
toggle:Set(true) inputBox:Set("2000") slider:Set(200)
assert(not app.enabled and app.speed==60)
app.Unload() assert(destroyed==1)
return "PASS: reset, appearance, drag, resize, unload and disconnected callbacks (mock)"
`;
const state = await LuauState.createAsync();
try { console.log(await state.loadstring(fixture + '\n do\n' + source + '\nend\n' + tests, 'lifecycle', true)()); }
finally { state.destroy(); }
