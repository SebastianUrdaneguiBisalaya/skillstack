// Records the data requests a page makes. Run it through capture.sh.
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";

const { chromium } = createRequire(join(process.cwd(), "package.json"))("playwright");

const args = process.argv.slice(2);
let url = "", actionsFile = "", wait = 3000;
const allowPost = [];
while (args.length) {
  const flag = args.shift();
  if (flag === "--url") url = args.shift() ?? "";
  else if (flag === "--actions") actionsFile = args.shift() ?? "";
  else if (flag === "--wait") wait = Number(args.shift()) * 1000;
  else if (flag === "--approved-post") allowPost.push(args.shift() ?? "");
  else fail(`unknown argument '${flag}' (see the usage in capture.sh)`, 2);
}
if (!/^https?:\/\//.test(url)) fail("--url must start with http:// or https://", 2);
if (!(wait >= 0 && wait <= 60000)) fail("--wait must be 0 to 60 seconds", 2);
if (allowPost.some((p) => !/^https?:\/\/.+/.test(p))) fail("--approved-post needs the full URL", 2);
const actions = actionsFile ? JSON.parse(readFileSync(actionsFile, "utf8")) : [];
if (actions.length > 30) fail("at most 30 actions", 2);

function fail(message, code) {
  console.error(message);
  process.exit(code);
}

const SECRET = /key|token|secret|pass|auth|session|sig|cookie|credential|csrf|jwt/i;
const SAFE_HEADERS = ["accept", "content-type", "x-requested-with"];
const jwt = /eyJ[\w-]{8,}\.eyJ[\w-]+\.[\w-]*/g;

function cleanUrl(raw) {
  const u = new URL(raw);
  u.username = u.password = "";
  for (const name of [...u.searchParams.keys()]) {
    if (SECRET.test(name)) u.searchParams.set(name, "REDACTED");
  }
  return u.toString().replace(/REDACTED/g, "<redacted>").replace(jwt, "<redacted>");
}

// Body shape only: names and types, never values.
function shape(value, depth = 0) {
  if (Array.isArray(value)) return value.length && depth < 3 ? [shape(value[0], depth + 1)] : [];
  if (value && typeof value === "object") {
    if (depth >= 3) return "object";
    return Object.fromEntries(Object.entries(value).slice(0, 40).map(([k, v]) => [k, shape(v, depth + 1)]));
  }
  return value === null ? "null" : typeof value;
}

function postShape(body) {
  if (!body) return undefined;
  try {
    return shape(JSON.parse(body));
  } catch {
    const keys = [...new URLSearchParams(body).keys()];
    return keys.length ? keys.slice(0, 40) : "unreadable";
  }
}

const requests = [];
const blocked = [];
const pending = [];
let limited = false;

const browser = await chromium.launch();
try {
  // Service workers would hide requests from the route below.
  const context = await browser.newContext({ serviceWorkers: "block" });
  // Only reads leave the browser: a click must never create, change or delete data.
  await context.route("**/*", (route) => {
    const req = route.request();
    const method = req.method();
    if (["GET", "HEAD", "OPTIONS"].includes(method) || (method === "POST" && allowPost.includes(req.url()))) {
      return route.continue();
    }
    blocked.push({ method, url: cleanUrl(req.url()), body: postShape(req.postData()) });
    return route.abort();
  });
  await context.routeWebSocket?.(/.*/, (socket) => {
    blocked.push({ method: "WEBSOCKET", url: cleanUrl(socket.url()) });
    socket.close();
  });

  const page = await context.newPage();
  page.on("response", (res) => {
    const req = res.request();
    const type = res.headers()["content-type"] ?? "";
    if (res.status() === 429) limited = true;
    if (!["xhr", "fetch"].includes(req.resourceType()) && !/json|xml|csv|spreadsheet/.test(type)) return;
    if (/image|font|css|javascript/.test(type)) return;
    pending.push(
      (async () => {
        const headers = await req.allHeaders().catch(() => ({}));
        const entry = {
          method: req.method(),
          url: cleanUrl(req.url()),
          status: res.status(),
          contentType: type,
          headers: Object.fromEntries(Object.entries(headers).filter(([k]) => SAFE_HEADERS.includes(k))),
          // Names only: tells which headers may be required, without their values.
          otherHeaders: Object.keys(headers).filter((k) => !k.startsWith(":") && !SAFE_HEADERS.includes(k)),
          requestBody: postShape(req.postData()),
        };
        if (type.includes("json")) entry.responseShape = await res.json().then(shape).catch(() => "unreadable");
        requests.push(entry);
      })(),
    );
  });

  const settle = async () => {
    await page.waitForLoadState("networkidle", { timeout: 15000 }).catch(() => {});
    await page.waitForTimeout(Math.max(wait, 500));
  };

  const main = await page.goto(url, { waitUntil: "domcontentloaded", timeout: 30000 });
  await settle();

  const wall = async () => {
    if (main && [401, 403].includes(main.status())) return `HTTP ${main.status()}`;
    if (await page.locator("input[type=password]:visible").count()) return "login form";
    if (/just a moment|attention required|are you a robot/i.test(await page.title())) return "bot challenge";
    const frames = page.locator('iframe[src*="captcha"], iframe[src*="challenges.cloudflare.com"]');
    for (const frame of await frames.all()) {
      const box = await frame.boundingBox();
      // Smaller frames are the invisible badge, which does not block the page.
      if (box && box.width > 260 && box.height > 60) return "captcha";
    }
    return "";
  };

  let stop = await wall();
  for (const action of actions) {
    if (stop || limited) break;
    await page.waitForTimeout(1000);
    if (action.click) await page.click(action.click, { timeout: 10000 });
    else if (action.fill) await page.fill(action.fill, String(action.value ?? ""), { timeout: 10000 });
    else if (action.select) await page.selectOption(action.select, String(action.value ?? ""), { timeout: 10000 });
    else if (action.press) await page.keyboard.press(action.press);
    else fail(`unknown action ${JSON.stringify(action)}: use click, fill, select or press`, 2);
    await settle();
    stop = await wall();
  }
  await Promise.all(pending);

  const kind = requests.length ? "data requests found" : "no data requests: the data is in the HTML (scraping)";
  console.log(JSON.stringify({ page: cleanUrl(page.url()), kind, requests, blocked }, null, 2));
  if (stop) {
    console.error(`STOP: ${stop} detected. Tell the user; do not bypass it.`);
    process.exitCode = 3;
  } else if (limited) {
    console.error("STOP: rate limited (429)");
    process.exitCode = 3;
  }
} finally {
  await browser.close();
}
