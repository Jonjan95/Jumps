// Screenshots of the replay player through headless Edge (Chrome DevTools
// Protocol, Node's own WebSocket). Usage: node capture.mjs <jobs.json>
// jobs.json: { "page": "<file url>", "browser": "<msedge.exe>", "shots": [ { "story", "i", "out" } ] }
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync, existsSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const job = JSON.parse(readFileSync(process.argv[2], "utf8"));
const profile = mkdtempSync(join(tmpdir(), "jumps-replay-"));
const edge = spawn(job.browser, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
  "--remote-debugging-port=0", `--user-data-dir=${profile}`, "--force-device-scale-factor=1", "about:blank"],
  { stdio: "ignore" });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let port;
for (let k = 0; k < 100 && !port; k++) {
  await sleep(100);
  const f = join(profile, "DevToolsActivePort");
  if (existsSync(f)) port = readFileSync(f, "utf8").split("\n")[0].trim();
}
if (!port) { edge.kill(); throw new Error("Edge did not start"); }
const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
const page = targets.find(t => t.type === "page");
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((ok, bad) => { ws.onopen = ok; ws.onerror = bad; });
let seq = 0; const waiting = new Map();
const warnings = new Set();
ws.onmessage = e => {
  const m = JSON.parse(e.data);
  if (m.id && waiting.has(m.id)) { waiting.get(m.id)(m); waiting.delete(m.id); }
  if (m.method === "Runtime.consoleAPICalled") warnings.add(m.params.type + ": " + m.params.args.map(a => a.value).join(" "));
  if (m.method === "Runtime.exceptionThrown") warnings.add("error: " + JSON.stringify(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text));
};
const send = (method, params = {}) => new Promise(ok => { const id = ++seq; waiting.set(id, ok); ws.send(JSON.stringify({ id, method, params })); });
const evaluate = async expr => {
  const r = await send("Runtime.evaluate", { expression: expr, returnByValue: true, awaitPromise: true });
  if (r.result?.exceptionDetails) throw new Error(JSON.stringify(r.result.exceptionDetails));
  return r.result?.result?.value;
};
await send("Page.enable"); await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: 2400, height: 1600, deviceScaleFactor: 1, mobile: false });
await send("Page.navigate", { url: job.page });
for (let k = 0; k < 200 && (await evaluate("document.title")) !== "ready"; k++) await sleep(50);
if ((await evaluate("document.title")) !== "ready") {
  console.log([...warnings].join(String.fromCharCode(10)));
  ws.close(); edge.kill();
  throw new Error("the player page did not get ready");
}
for (const s of job.shots) {
  const size = await evaluate(`drawFor(${JSON.stringify(s.story)}, ${s.i})`);
  await evaluate("new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)))");
  const shot = await send("Page.captureScreenshot", { format: "png",
    clip: { x: 0, y: 0, width: size.w, height: size.h, scale: 1 } });
  writeFileSync(s.out, Buffer.from(shot.result.data, "base64"));
  if (size.real) writeFileSync(s.out + ".json", JSON.stringify(size.real));
}
ws.close(); edge.kill();
await sleep(300);
try { rmSync(profile, { recursive: true, force: true }); } catch {}
for (const w of warnings) console.log("page " + w);
console.log(`captured ${job.shots.length}`);
