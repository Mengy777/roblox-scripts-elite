// Exercises the application against an Obsidian API mock. Rendering requires Roblox.
import fs from 'node:fs';
import { pathToFileURL } from 'node:url';
const { LuauState } = await import(pathToFileURL(process.argv[2]).href);
const source = fs.readFileSync(new URL('../projects/infinity-universe/InfinityUniverse.lua', import.meta.url), 'utf8');
const start = source.indexOf('local env = getgenv');
const library = source.indexOf('local function createObsidian()', start);
const app = source.indexOf('-- BEGIN INFINITY APPLICATION', library);
if (start < 0 || library < 0 || app < 0) throw Error('Application markers missing');
const slider = source.slice(source.indexOf('    function Funcs:AddSlider('), source.indexOf('    function Funcs:AddDropdown('));
if (!slider.includes('Info.Compact and 15 or 33') || !slider.includes('Parent = Bar,') ||
    !slider.includes('Parent = Fill,') || slider.includes('local Thumb ='))
  throw Error('Native slider layout changed');
if (!source.slice(app).includes('Name = "InfinityWordmark", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(65, 0)'))
  throw Error('Wordmark offset changed');
const fixture = `
local saved, tabs, widgets, links = {}, {}, {}, {}
local function signal()
 local s={listeners={}}
 function s:Connect(fn)
  local c={Connected=true,fn=fn}
  function c:Disconnect() self.Connected=false end
  table.insert(self.listeners,c) table.insert(links,c) return c
 end
 function s:Fire(...) for _,c in ipairs(self.listeners) do if c.Connected then c.fn(...) end end end
 return s
end
local function vector(x,y) return setmetatable({X=x,Y=y},{__sub=function(a,b) return vector(a.X-b.X,a.Y-b.Y) end}) end
Vector2={new=vector}
local function dim(s,o) return {Scale=s,Offset=o} end
UDim={new=dim}
UDim2={new=function(x,ox,y,oy) return {X=dim(x,ox),Y=dim(y,oy)} end,
 fromOffset=function(x,y) return {X=dim(0,x),Y=dim(0,y)} end,
 fromScale=function(x,y) return {X=dim(x,0),Y=dim(y,0)} end}
Color3={fromRGB=function(r,g,b) return {R=r/255,G=g/255,B=b/255} end,
 new=function(r,g,b) return {R=r,G=g,B=b} end,
 fromHSV=function(h,s,v) return {R=h,G=s,B=v} end}
ColorSequenceKeypoint={new=function(t,c) return {t,c} end}
ColorSequence={new=function(stops) return stops end}
Enum={KeyCode={RightShift=1},Font={BuilderSans=1,Gotham=2,Roboto=3,Code=4,Arcade=5},
 TextXAlignment={Left=1},EasingStyle={Quad=1},EasingDirection={Out=1},
 UserInputType={MouseButton1=1,MouseButton2=2,MouseMovement=3}}
TweenInfo={new=function(...) return {...} end}
function getgenv() return saved end
local input={InputBegan=signal(),InputChanged=signal(),InputEnded=signal(),WindowFocusReleased=signal(),mouse=vector(200,200)}
function input:GetMouseLocation() return self.mouse end
local player={CharacterRemoving=signal()}
local services={Players={LocalPlayer=player},RunService={Heartbeat=signal(),RenderStepped=signal(),PreSimulation=signal()},UserInputService=input,
 GuiService={GetGuiInset=function() return vector(0,0) end}}
function gameGet(_,name) return services[name] end
game={GetService=gameGet}
workspace={CurrentCamera={ViewportSize=vector(1920,1080)}}
Instance={new=function(kind) return {ClassName=kind,Activated=signal()} end}
local visibility, sizeChanged=signal(),signal()
local frame={Size=UDim2.fromOffset(480,320),Position=UDim2.fromOffset(10,10),AbsolutePosition=vector(10,10),Visible=false,BackgroundTransparency=0}
function frame:GetDescendants() return {} end
function frame:IsA(class) return class=='GuiObject' end
function frame:GetPropertyChangedSignal(name) return name=='Size' and sizeChanged or visibility end
local win={MainFrame=frame,IconHolder={Parent={Parent={}}}}
function win:SetSidebarWidth(v) self.sidebar=v end
local function widget(id,info)
 local w={Value=info.Default,info=info}
 function w:SetValue(v) self.Value=v if self.info.Callback then self.info.Callback(v) end end
 function w:SetValueRGB(v) self:SetValue(v) end
 function w:SetText(v) self.Text=v end
 function w:Display() self.displayed=self.info.FormatDisplayValue and self.info.FormatDisplayValue(self,self.Value) end
 widgets[id]=w return w
end
local function group()
 local g={}
 for _,method in ipairs({'AddToggle','AddSlider','AddInput','AddDropdown'}) do
  g[method]=function(_,id,info) return widget(id,info) end
 end
 function g:AddLabel(text)
  return {AddColorPicker=function(_,id,info) return widget(id,info) end}
 end
 function g:AddButton(info) local w=widget(info.Text,info) w.Holder={} function w:AddButton(child) return widget(child.Text,child) end return w end
 return g
end
function win:AddTab(name)
 local tab={Name=type(name)=='table' and name.Name or name}
 function tab:AddGroupbox() return group() end
 function tab:Show() self.shown=true end
 function tab:Resize() end
 table.insert(tabs,tab) return tab
end
local lib={Scheme={},DPIScale=1,Tabs=tabs,WindowContainer={},ScreenGui={},Toggled=false}
function lib:OnUnload(fn) self.unloadCallback=fn end
function lib:CreateWindow(info) self.windowInfo=info return win end
function lib:UpdateColorsUsingRegistry() self.colorUpdates=(self.colorUpdates or 0)+1 end
function lib:SetDPIScale(v) self.DPIScale=v/100 end
function lib:SetFont(v) self.font=v end
function lib:Toggle(v) self.Toggled=v frame.Visible=v visibility:Fire() end
function lib:MouseIsOverFrame() return true end
function lib:Notify() self.notified=true end
function lib:Unload() self.Unloaded=true self.unloadCallback() end
local function createObsidian() return lib end
`;
const tests = `
local app=saved.InfinityUniverse
assert(app.alive and not app.enabled and lib.Toggled and #tabs==3 and tabs[1].shown)
assert(tabs[1].Name=='Функции')
assert(lib.windowInfo.Compact and lib.windowInfo.ShowCustomCursor and lib.windowInfo.Font==Enum.Font.BuilderSans
 and lib.windowInfo.ToggleKeybind==Enum.KeyCode.RightShift)
assert(widgets.InfinitySpeed.info.FormatDisplayValue(nil,speedToPosition(60))=='60')
assert(positionToSpeed(0)==5 and positionToSpeed(600)==100 and positionToSpeed(1000)==500)
for n=5,500 do assert(positionToSpeed(speedToPosition(n))==n) end
widgets.InfinityFlight:SetValue(true)
widgets.InfinitySpeed:SetValue(speedToPosition(100))
assert(app.enabled and app.speed==100 and widgets.InfinityExactSpeed.Value=='100')
widgets.InfinityExactSpeed:SetValue('1200')
assert(app.speed==1200 and widgets.InfinitySpeed.Value==1000)
widgets.InfinityExactSpeed:SetValue('bad')
assert(app.speed==1200 and widgets.InfinityExactSpeed.Value=='1200' and lib.notified)
widgets['Расширенные значения'].info.Func()
assert(app.extended and positionToSpeed(1000)==200000 and positionToSpeed(600)==100)
local previousSpeed=0
for position=0,1000 do
 local speed=positionToSpeed(position)
 assert(speed>=previousSpeed and speed>=5 and speed<=200000)
 previousSpeed=speed
end
assert(app.speed==1200 and widgets.InfinityExactSpeed.Value=='1200')
widgets.InfinitySpeed:SetValue(1000)
assert(app.speed==200000 and widgets.InfinityExactSpeed.Value=='200000')
widgets.InfinityExactSpeed:SetValue('1e7')
assert(app.speed==10000000 and widgets.InfinitySpeed.Value==1000)
widgets['Расширенные значения'].info.Func()
assert(not app.extended and positionToSpeed(1000)==500 and app.speed==10000000)
assert(widgets.InfinitySpeed.displayed=='500','range change did not refresh the slider label')
assert(widgets.InfinityExactSpeed.Value=='1e7')
widgets['Расширенные значения'].info.Func()
widgets.InfinityNoclip:SetValue(true)
local resetButton=widgets['Сброс (60)']
assert(resetButton.Holder.Size.X.Scale==1 and resetButton.Holder.Size.Y.Offset==18)
resetButton.info.Func()
assert(app.speed==60 and app.extended and app.noclip and app.enabled)
assert(widgets.InfinitySpeed.Value==speedToPosition(60) and widgets.InfinityExactSpeed.Value=='60')
widgets.InfinityNoclip:SetValue(false)
widgets['Расширенные значения'].info.Func()
local function part(value)
 local p={CanCollide=value}
 function p:IsA(class) return class=='BasePart' end
 return p
end
local function character(parts)
 local c={DescendantAdded=signal(),DescendantRemoving=signal()}
 function c:GetDescendants() return parts end
 return c
end
local solid,ghost=part(true),part(false)
player.Character=character({solid,ghost})
widgets.InfinityNoclip:SetValue(true)
assert(app.noclip and not solid.CanCollide and not ghost.CanCollide)
solid.CanCollide=true services.RunService.PreSimulation:Fire()
assert(not solid.CanCollide)
local late=part(true)
player.Character.DescendantAdded:Fire(late) assert(not late.CanCollide)
player.Character.DescendantRemoving:Fire(late) assert(late.CanCollide)
widgets.InfinityNoclip:SetValue(false)
assert(solid.CanCollide and not ghost.CanCollide and app.enabled,'Noclip interfered with flight')
widgets.InfinityNoclip:SetValue(true)
player.CharacterRemoving:Fire(player.Character)
assert(solid.CanCollide and not ghost.CanCollide)
local replacement=part(true)
player.Character=character({replacement})
services.RunService.PreSimulation:Fire()
assert(not replacement.CanCollide and app.noclip)
widgets.InfinityFlight:SetValue(false)
assert(app.noclip and not replacement.CanCollide,'flight toggle disabled Noclip')
widgets['Расширенные значения'].info.Func()
assert(app.extended)
widgets.InfinityTheme:SetValue('Midnight')
widgets.InfinityFont:SetValue('Code') assert(lib.font==Enum.Font.Code)
widgets.InfinityCustomAccent:SetValue(true) assert(lib.Scheme.AccentColor==widgets.InfinityAccent.Value)
widgets.InfinityScale:SetValue(115) assert(lib.DPIScale==1.15)
widgets.InfinityWidth:SetValue(650) assert(win.MainFrame.Size.X.Offset==650)
widgets['Сбросить оформление'].info.Func()
assert(lib.DPIScale==1 and win.MainFrame.Size.X.Offset==600 and win.MainFrame.Size.Y.Offset==400
 and lib.font==Enum.Font.BuilderSans and widgets.InfinityTheme.Value=='Obsidian')
frame.Size=UDim2.fromOffset(600,400) sizeChanged:Fire()
assert(widgets.InfinityWidth.Value==600 and widgets.InfinityHeight.Value==400)
widgets['Сбросить настройки'].info.Func()
assert(not app.enabled and app.speed==60 and widgets.InfinityExactSpeed.Value=='60')
assert(not app.noclip and not app.extended and replacement.CanCollide)
local initial=frame.Position
input.InputBegan:Fire({UserInputType=2})
input.mouse=vector(240,220)
input.InputChanged:Fire({UserInputType=3})
assert(frame.Position.X.Offset==initial.X.Offset+40 and frame.Position.Y.Offset==initial.Y.Offset+20)
input.InputEnded:Fire({UserInputType=2})
widgets.InfinityNoclip:SetValue(true) assert(not replacement.CanCollide)
widgets['Выгрузить скрипт'].info.Func()
assert(not app.alive and lib.Unloaded and saved.InfinityUniverse==nil)
assert(replacement.CanCollide,'unload did not restore collisions')
for _,c in ipairs(links) do assert(not c.Connected) end
app.Unload()
return 'PASS: Obsidian adapter mock, speed mapping, settings and unload'
`;
const state = await LuauState.createAsync();
try { console.log(await state.loadstring(fixture + source.slice(start, library) + source.slice(app) + tests, 'lifecycle', true)()); }
finally { state.destroy(); }
