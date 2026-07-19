/** Shared fetch helpers — sends session cookies. */
async function api(path, options = {}) {
  const opts = {
    credentials: "same-origin",
    headers: { "Content-Type": "application/json", ...(options.headers || {}) },
    ...options,
  };
  if (opts.body && typeof opts.body === "object") {
    opts.body = JSON.stringify(opts.body);
  }
  const res = await fetch(path, opts);
  let data = null;
  try {
    data = await res.json();
  } catch {
    data = {};
  }
  if (!res.ok) {
    const err = new Error(data.error || `HTTP ${res.status}`);
    err.status = res.status;
    err.data = data;
    throw err;
  }
  return data;
}

function money(n) {
  return "৳" + Number(n || 0).toLocaleString("en-BD");
}

/** Parse products.images JSON array (or plain string) → first image URL. */
function productImage(product) {
  const fallback = "/images/products/asus-vivobook.png";
  let raw = product?.images;
  if (!raw) return fallback;
  if (typeof raw !== "string") return fallback;
  try {
    const parsed = JSON.parse(raw);
    if (Array.isArray(parsed) && parsed[0]) return parsed[0];
  } catch {
    if (raw.startsWith("/")) return raw;
  }
  return fallback;
}

function showToast(msg, isError = false) {
  let el = document.getElementById("toast");
  if (!el) {
    el = document.createElement("div");
    el.id = "toast";
    document.body.appendChild(el);
  }
  el.textContent = msg;
  el.className = "toast show" + (isError ? " error" : "");
  clearTimeout(el._t);
  el._t = setTimeout(() => el.classList.remove("show"), 2800);
}
