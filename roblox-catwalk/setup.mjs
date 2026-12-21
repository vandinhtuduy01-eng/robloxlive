// setup.mjs — build TikTokCatwalk.rbxlx từ roblox/src
// Mọi file .luau trong roblox/src/server  -> ModuleScript dưới ServerScriptService
// Mọi file .luau trong roblox/src/client  -> LocalScript   dưới StarterPlayer/StarterPlayerScripts
// Config.luau: RelayUrl + RelayKey được ghi đè lúc build (ĐỊNH DẠNG 2 DÒNG KHÔNG ĐỔI):
//   Config.RelayKey = "..."
//   Config.RelayUrl = "..."
import { readFileSync, writeFileSync, readdirSync, existsSync, mkdirSync } from "node:fs";
import { join, basename } from "node:path";
import { execSync } from "node:child_process";

const ROOT = process.cwd();
const SRC = join(ROOT, "roblox", "src");
const OUT_DIR = join(ROOT, "roblox");
const OUT = join(OUT_DIR, "TikTokCatwalk.rbxlx");

// ---- đọc config build (tùy chọn) ----
let relayUrl = process.env.RELAY_URL || "http://127.0.0.1:8788";
let relayKey = process.env.RELAY_KEY || "demo-key";
try {
  const bc = JSON.parse(readFileSync(join(ROOT, "build.config.json"), "utf8"));
  relayUrl = bc.relayUrl || relayUrl;
  relayKey = bc.relayKey || relayKey;
} catch {}

// ---- rojo? ----
let hasRojo = false;
try { execSync("rojo --version", { stdio: "ignore" }); hasRojo = true; } catch {}

function patchConfig(src) {
  // Giữ nguyên định dạng đúng 2 dòng gán giá trị:
  const keyRe = /^(\s*Config\.RelayKey\s*=\s*)".*"(,?)\s*$/m;
  const urlRe = /^(\s*Config\.RelayUrl\s*=\s*)".*"(,?)\s*$/m;
  if (!keyRe.test(src) || !urlRe.test(src)) {
    throw new Error("setup.mjs: không tìm thấy 2 dòng 'Config.RelayKey = \"...\"' / 'Config.RelayUrl = \"...\"' trong Config.luau — đừng đổi định dạng.");
  }
  return src.replace(keyRe, (_, p, c) => `${p}"${relayKey}"${c}`).replace(urlRe, (_, p, c) => `${p}"${relayUrl}"${c}`);
}

if (hasRojo) {
  // Build bằng Rojo nếu có
  console.log("Found Rojo -> build via rojo serve-less build");
  execSync(`rojo build -o "${OUT}"`, { stdio: "inherit" });
  console.log("Built", OUT);
  process.exit(0);
}

// ---- Fallback: tự sinh rbxlx XML ----
console.warn("Không tìm thấy 'rojo' trong PATH. Dùng fallback sinh rbxlx trực tiếp.");
console.warn("(Khuyến nghị cài Rojo để build chuẩn nhất: https://github.com/rojo-rbx/rojo)");

const esc = (s) => s
  .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
  .replace(/"/g, "&quot;").replace(/\r/g, "&#xD;");

let nextId = 1000;
const id = () => `RBX${(nextId++).toString(16).toUpperCase().padStart(8, "0")}${Math.floor(Math.random() * 1e8).toString().padStart(9, "0")}`;

function itemXml(type, name, source) {
  const iid = id();
  return [
    `<Item class="${type}" referent="${iid}">`,
    `  <Properties>`,
    `    <string name="Name">${esc(name)}</string>`,
    `  </Properties>`,
    `  <Item class="Source" referent="${id()}"><Properties><ProtectedString name="Source"><![CDATA[${source.replace(/]]>/g, "]]]]><![CDATA[>")}]]></ProtectedString></Properties></Item>`,
    `</Item>`,
  ].join("\n");
}

// NOTE: rbxlx thật sự dùng Source là property của chính Instance, không phải Item con.
//       Bản fallback dưới đây viết đúng theo schema rbxlx (ProtectedString nằm trong Properties của Item).
function moduleXml(type, name, source) {
  const referent = id();
  const body = `<![CDATA[${source.replaceAll("]]>", "]]]]><![CDATA[>")}]]>`;
  return [
    `<Item class="${type}" referent="${referent}">`,
    `  <Properties>`,
    `    <string name="Name">${esc(name)}</string>`,
    `    <ProtectedString name="Source">${body}</ProtectedString>`,
    `  </Properties>`,
    `</Item>`,
  ].join("\n");
}

function collect(dir) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir).filter((f) => f.endsWith(".luau")).map((f) => ({ name: basename(f, ".luau"), src: readFileSync(join(dir, f), "utf8") }));
}

const serverMods = collect(join(SRC, "server")).map((m) => moduleXml("ModuleScript", m.name, m.name === "Config" ? patchConfig(m.src) : m.src));
const clientMods = collect(join(SRC, "client")).map((m) => moduleXml("ModuleScript", m.name, m.src));

// Script chạy server (Script thường) require Main
const bootServer = `local sm = game:GetService("ServerScriptService")\nlocal function get(n)\n\tlocal ok, m = pcall(require, sm:WaitForChild(n))\n\tif not ok then warn("[boot] require "..n..": "..tostring(m)) end\n\treturn ok and m or nil\nend\nlocal cfg = get("Config")\nget("Util"); get("Scenery"); get("Aura"); get("Judgment"); get("Outfit")\nlocal main = get("Main")\nif main and main.start then task.spawn(main.start) end`;
const bootClient = `-- client placeholder giữ chỗ camera preview (không bắt buộc khi chơi in-game; camera do server điều khiển)`;

const xml = [
  `<roblox version="4">`,
  `<Item class="Workspace" referent="RBX0">`,
  `  <Properties><string name="Name">Workspace</string></Properties>`,
  `  <Item class="Camera" referent="RBX1"><Properties><string name="Name">Camera</string><CoordinateFrame name="CameraTransform"><X>-0</X><Y>5</Y><Z>0</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame></Properties></Item>`,
  `</Item>`,
  `<Item class="ServerScriptService" referent="RBX2"><Properties><string name="Name">ServerScriptService</string></Properties>`,
  ...serverMods.map((s) => "  " + s.split("\n").join("\n")),
  `</Item>`,
  `<Item class="Script" referent="RBX3"><Properties><string name="Name">CatwalkBoot</string><ProtectedString name="Source"><![CDATA[${bootServer}]]></ProtectedString></Properties></Item>`,
  `<Item class="StarterPlayer" referent="RBX4"><Properties><string name="Name">StarterPlayer</string></Properties>`,
  `  <Item class="StarterPlayerScripts" referent="RBX5"><Properties><string name="Name">StarterPlayerScripts</string></Properties>`,
  ...clientMods.map((s) => "  " + s),
  `  </Item></Item>`,
  `</roblox>`,
].join("\n");

mkdirSync(OUT_DIR, { recursive: true });
writeFileSync(OUT, xml);
console.log(`Đã build ${OUT}`);
console.log(`  RelayUrl = ${relayUrl}`);
console.log(`  RelayKey = ${relayKey}`);
console.log(`  Server modules: ${serverMods.length}, Client modules: ${clientMods.length}`);
console.log("MỞ BẰNG STUDIO: File > Open Play File. Nếu Studio báo lỗi format, hãy cài Rojo rồi chạy lại (xem README).");
