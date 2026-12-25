// MDC Digital Market — ZIP structural preflight.
// This is NOT antivirus scanning. It inspects ZIP central-directory metadata only.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "https://adelinmadec.github.io",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

function inspectZip(bytes: Uint8Array) {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const min = Math.max(0, bytes.length - 65557);
  let eocd = -1;
  for (let i = bytes.length - 22; i >= min; i--) {
    if (view.getUint32(i, true) === 0x06054b50) { eocd = i; break; }
  }
  if (eocd < 0) throw new Error("ZIP central directory not found");
  const disk = view.getUint16(eocd + 4, true);
  const centralDisk = view.getUint16(eocd + 6, true);
  const diskEntries = view.getUint16(eocd + 8, true);
  const entries = view.getUint16(eocd + 10, true);
  const centralSize = view.getUint32(eocd + 12, true);
  const centralOffset = view.getUint32(eocd + 16, true);
  const commentLength = view.getUint16(eocd + 20, true);
  if (disk || centralDisk || diskEntries !== entries) throw new Error("Multi-volume ZIP is not allowed");
  if (entries === 0 || entries > 5000) throw new Error("ZIP must contain between 1 and 5000 entries");
  if (centralSize === 0xffffffff || centralOffset === 0xffffffff) throw new Error("ZIP64 archives are not accepted yet");
  if (eocd + 22 + commentLength > bytes.length || centralOffset + centralSize > eocd)
    throw new Error("Invalid ZIP directory bounds");

  let pos = centralOffset, totalExpanded = 0, totalCompressed = 0;
  const names = new Set<string>();
  const dangerous = /\.(exe|dll|com|bat|cmd|ps1|vbs|vbe|js|jse|scr|msi|jar|apk|app|dmg|sh|bash|php|phtml|cgi|pl|pyc?)$/i;
  const findings: string[] = [];
  for (let n = 0; n < entries; n++) {
    if (pos + 46 > bytes.length || view.getUint32(pos, true) !== 0x02014b50)
      throw new Error("Malformed ZIP central directory");
    const flags = view.getUint16(pos + 8, true);
    const method = view.getUint16(pos + 10, true);
    const compressed = view.getUint32(pos + 20, true);
    const expanded = view.getUint32(pos + 24, true);
    const nameLen = view.getUint16(pos + 28, true);
    const extraLen = view.getUint16(pos + 30, true);
    const commentLen = view.getUint16(pos + 32, true);
    const external = view.getUint32(pos + 38, true);
    const end = pos + 46 + nameLen + extraLen + commentLen;
    if (end > bytes.length) throw new Error("Truncated ZIP entry");
    const nameBytes = bytes.slice(pos + 46, pos + 46 + nameLen);
    const name = new TextDecoder("utf-8", { fatal: false }).decode(nameBytes).replaceAll("\\", "/");
    if (!name || name.startsWith("/") || /^[a-z]:/i.test(name) ||
        name.split("/").some((part, index, all) => part === ".." || part === "." || (part === "" && index !== all.length - 1)))
      throw new Error("Unsafe archive path detected");
    if (names.has(name)) throw new Error("Duplicate archive entry detected");
    names.add(name);
    if (flags & 1) throw new Error("Encrypted ZIP entries are not accepted");
    if (![0, 8].includes(method)) throw new Error("Unsupported ZIP compression method");
    const unixMode = external >>> 16;
    if (((unixMode >>> 12) & 0xf) === 0xa) throw new Error("Symbolic links are not accepted");
    if (dangerous.test(name) && !name.endsWith("/")) findings.push("Executable or server-side file: " + name.slice(0, 120));
    totalExpanded += expanded;
    totalCompressed += compressed;
    if (totalExpanded > 500 * 1024 * 1024) throw new Error("Expanded archive exceeds 500 MiB");
    if (compressed === 0 && expanded > 1024 * 1024) throw new Error("Suspicious zero-size compressed entry");
    if (compressed > 0 && expanded / compressed > 100)
      throw new Error("Suspicious compression ratio above 100:1");
    pos = end;
  }
  if (pos !== centralOffset + centralSize) throw new Error("ZIP central directory size mismatch");
  return {
    entries, compressed_bytes: totalCompressed, expanded_bytes: totalExpanded,
    findings, note: "Metadata-only check. No file contents were decompressed or antivirus-scanned."
  };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);
  const auth = req.headers.get("Authorization") || "";
  const token = auth.replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Authentication required" }, 401);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server configuration incomplete" }, 500);

  const userClient = createClient(url, anonKey, { global: { headers: { Authorization: `Bearer ${token}` } } });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user) return json({ error: "Invalid session" }, 401);

  let productId: string;
  try { ({ productId } = await req.json()); } catch { return json({ error: "Invalid JSON" }, 400); }
  if (!productId || !/^[0-9a-f-]{36}$/i.test(productId)) return json({ error: "Invalid productId" }, 400);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  const { data: product, error: productError } = await admin.from("marketplace_products")
    .select("id,creator_id,zip_path,moderation_status,archive_check_status")
    .eq("id", productId).maybeSingle();
  if (productError || !product) return json({ error: "Submission not found" }, 404);
  if (product.creator_id !== userData.user.id) return json({ error: "Forbidden" }, 403);
  if (product.moderation_status === "approved") return json({ error: "Published items cannot be rescanned here" }, 409);
  const expectedPrefix = userData.user.id + "/" + productId + "/";
  if (!product.zip_path.startsWith(expectedPrefix) || product.zip_path.includes(".."))
    return json({ error: "ZIP path ownership check failed" }, 400);

  await admin.from("marketplace_products").update({
    archive_check_status: "checking", archive_check_report: {}, archive_sha256: null, archive_checked_at: null
  }).eq("id", productId);

  try {
    const { data: file, error: downloadError } = await admin.storage.from("mdc-product-submissions").download(product.zip_path);
    if (downloadError || !file) throw new Error("Private ZIP could not be downloaded");
    if (file.size < 22 || file.size > 100 * 1024 * 1024) throw new Error("ZIP must be between 22 bytes and 100 MiB");
    const bytes = new Uint8Array(await file.arrayBuffer());
    const digest = await crypto.subtle.digest("SHA-256", bytes);
    const sha256 = [...new Uint8Array(digest)].map(x => x.toString(16).padStart(2, "0")).join("");
    const report = inspectZip(bytes);
    await admin.from("marketplace_products").update({
      archive_check_status: "valid", archive_check_report: report, archive_sha256: sha256, archive_checked_at: new Date().toISOString()
    }).eq("id", productId);
    return json({ ok: true, status: "valid", sha256, report });
  } catch (error) {
    const message = error instanceof Error ? error.message : "Archive check failed";
    await admin.from("marketplace_products").update({
      archive_check_status: "rejected", archive_check_report: { error: message }, archive_sha256: null, archive_checked_at: new Date().toISOString()
    }).eq("id", productId);
    return json({ ok: false, status: "rejected", error: message }, 422);
  }
});
