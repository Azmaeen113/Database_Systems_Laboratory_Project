let currentUser = null;
let authMode = "login";

async function refreshUser() {
  const data = await api("/api/auth/me");
  currentUser = data.user;
  renderAuth();
  if (currentUser?.role === "buyer") {
    refreshCartBadge();
  }
}

function renderAuth() {
  const area = document.getElementById("authArea");
  const navSeller = document.getElementById("navSeller");
  const navAdmin = document.getElementById("navAdmin");

  navSeller.classList.toggle("hidden", !(currentUser && (currentUser.role === "seller" || currentUser.role === "admin")));
  navAdmin.classList.toggle("hidden", !(currentUser && currentUser.role === "admin"));

  if (!currentUser) {
    area.innerHTML = `<button type="button" class="btn ghost" id="loginOpenBtn">Login</button>`;
    document.getElementById("loginOpenBtn").onclick = openAuth;
    return;
  }
  area.innerHTML = `
    <span class="user-chip">${currentUser.name} · ${currentUser.role}</span>
    <button type="button" class="btn ghost" id="logoutBtn">Logout</button>
  `;
  document.getElementById("logoutBtn").onclick = async () => {
    await api("/api/auth/logout", { method: "POST" });
    currentUser = null;
    renderAuth();
    showToast("Logged out");
    showPanel("products");
  };
}

function openAuth() {
  authMode = "login";
  syncAuthForm();
  document.getElementById("authDialog").showModal();
}

function syncAuthForm() {
  document.getElementById("authTitle").textContent = authMode === "login" ? "Login" : "Register";
  document.getElementById("authSubmit").textContent = authMode === "login" ? "Login" : "Create account";
  document.getElementById("authToggle").textContent =
    authMode === "login" ? "Need an account?" : "Have an account?";
  document.getElementById("registerExtra").classList.toggle("hidden", authMode === "login");
}

async function loadCategories() {
  try {
    const data = await api("/api/products/categories");
    const sel = document.getElementById("categorySelect");
    const current = sel.value;
    sel.innerHTML = '<option value="">All categories</option>';
    (data.categories || []).forEach((c) => {
      const opt = document.createElement("option");
      opt.value = c.name;
      opt.textContent = c.name;
      sel.appendChild(opt);
    });
    if (current) sel.value = current;
  } catch {
    /* ignore */
  }
}

async function loadProducts(options = {}) {
  const { scroll = false } = options;
  showPanel("products");
  const grid = document.getElementById("productGrid");
  grid.innerHTML = '<p class="loading">Loading products...</p>';

  const params = new URLSearchParams();
  const sort = document.getElementById("sortSelect").value || "newest";
  const q = document.getElementById("searchInput").value.trim();
  const cat = document.getElementById("categorySelect").value;
  const minP = document.getElementById("minPrice").value;
  const maxP = document.getElementById("maxPrice").value;

  params.set("sort", sort);
  if (q) params.set("q", q);
  if (cat) params.set("category", cat);
  if (minP !== "" && minP != null) params.set("min_price", minP);
  if (maxP !== "" && maxP != null) params.set("max_price", maxP);

  try {
    const data = await api(`/api/products/?${params.toString()}`);
    const products = data.products || [];
    renderProducts(products);
    const meta = document.getElementById("resultMeta");
    if (meta) {
      const bits = [`${products.length} product${products.length === 1 ? "" : "s"}`];
      if (q) bits.push(`for “${q}”`);
      if (cat) bits.push(`in ${cat}`);
      meta.textContent = bits.join(" ");
    }
    if (scroll) {
      document.getElementById("products")?.scrollIntoView({ behavior: "smooth", block: "start" });
    }
  } catch (err) {
    grid.innerHTML = `<p class="error">${err.message}. Is Flask running?</p>`;
  }
}

function clearFilters() {
  document.getElementById("searchInput").value = "";
  document.getElementById("categorySelect").value = "";
  document.getElementById("minPrice").value = "";
  document.getElementById("maxPrice").value = "";
  document.getElementById("sortSelect").value = "newest";
  loadProducts({ scroll: true });
}

function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  if (!products.length) {
    grid.innerHTML = '<p class="error">No products found.</p>';
    return;
  }
  grid.innerHTML = products
    .map(
      (p) => `
    <article class="product-card" data-id="${p.product_id}">
      <div class="product-media">
        <img src="${productImage(p)}" alt="${escapeHtml(p.name)}" loading="lazy">
      </div>
      <div class="product-top">
        <span class="cat-pill">${p.category_name || ""}</span>
        <span class="rating">★ ${Number(p.avg_rating || 0).toFixed(1)}</span>
      </div>
      <h3>${escapeHtml(p.name)}</h3>
      <p class="shop">${escapeHtml(p.shop_name || "")}</p>
      <p class="price">${money(p.price)}</p>
      ${p.discount_pct ? `<p class="disc">${p.discount_pct}% off</p>` : ""}
      <div class="card-actions">
        <button type="button" class="btn secondary detail-btn">Details</button>
        <button type="button" class="btn ghost wish-btn">Wish</button>
        <button type="button" class="btn primary add-btn">Add to cart</button>
      </div>
    </article>`
    )
    .join("");

  grid.querySelectorAll(".product-card").forEach((card) => {
    const id = Number(card.dataset.id);
    card.querySelector(".detail-btn").onclick = () => openDetail(id);
    card.querySelector(".add-btn").onclick = () => addToCart(id);
    card.querySelector(".wish-btn").onclick = () => addToWishlist(id);
  });
}

function escapeHtml(s) {
  return String(s)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

async function openDetail(id) {
  const dlg = document.getElementById("detailDialog");
  const body = document.getElementById("detailBody");
  body.innerHTML = "<p class='loading'>Loading...</p>";
  dlg.showModal();
  try {
    const p = await api(`/api/products/${id}`);
    const reviews = (p.reviews || [])
      .map(
        (r) => `
      <li>
        <strong>${escapeHtml(r.buyer_name)}</strong> ★${r.rating}
        <p>${escapeHtml(r.review_comment || "")}</p>
      </li>`
      )
      .join("") || "<li class='muted'>No reviews yet</li>";

    body.innerHTML = `
      <div class="detail-media">
        <img src="${productImage(p)}" alt="${escapeHtml(p.name)}">
      </div>
      <h2>${escapeHtml(p.name)}</h2>
      <p class="shop">${escapeHtml(p.shop_name)} · ${escapeHtml(p.category_name)}</p>
      <p class="price">${money(p.price)}</p>
      <p>Stock: ${p.stock_qty} · Rating ★${Number(p.avg_rating || 0).toFixed(1)} (${p.review_count || 0})</p>
      <p class="desc">${escapeHtml(p.description || "")}</p>
      <div class="card-actions" style="margin:0.8rem 0">
        <button type="button" class="btn primary" id="detailAdd">Add to cart</button>
        <button type="button" class="btn ghost" id="detailWish">Add to wishlist</button>
      </div>
      <h3>Reviews</h3>
      <ul class="review-list">${reviews}</ul>
      ${
        currentUser?.role === "buyer"
          ? `<form id="reviewForm" class="review-form">
              <h4>Write a review</h4>
              <label>Rating
                <select name="rating">
                  <option value="5">5</option><option value="4">4</option>
                  <option value="3">3</option><option value="2">2</option><option value="1">1</option>
                </select>
              </label>
              <label>Comment <input name="comment" maxlength="500"></label>
              <button class="btn secondary" type="submit">Submit</button>
            </form>`
          : ""
      }
    `;
    document.getElementById("detailAdd").onclick = () => addToCart(id);
    document.getElementById("detailWish").onclick = () => addToWishlist(id);
    const form = document.getElementById("reviewForm");
    if (form) {
      form.onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(form);
        try {
          await api(`/api/products/${id}/reviews`, {
            method: "POST",
            body: { rating: Number(fd.get("rating")), comment: fd.get("comment") },
          });
          showToast("Review added");
          openDetail(id);
        } catch (err) {
          showToast(err.message, true);
        }
      };
    }
  } catch (err) {
    body.innerHTML = `<p class="error">${err.message}</p>`;
  }
}

async function addToCart(productId) {
  if (!currentUser) {
    openAuth();
    showToast("Login as a buyer first", true);
    return;
  }
  if (currentUser.role !== "buyer") {
    showToast("Only buyers can add to cart", true);
    return;
  }
  try {
    await api("/api/cart/add", {
      method: "POST",
      body: { product_id: productId, quantity: 1 },
    });
    showToast("Added to cart");
    refreshCartBadge();
  } catch (err) {
    showToast(err.message, true);
  }
}

async function addToWishlist(productId) {
  if (!currentUser) {
    openAuth();
    showToast("Login as a buyer first", true);
    return;
  }
  if (currentUser.role !== "buyer") {
    showToast("Only buyers can use wishlist", true);
    return;
  }
  try {
    const data = await api("/api/wishlist/add", {
      method: "POST",
      body: { product_id: productId },
    });
    showToast(data.message || "Added to wishlist");
  } catch (err) {
    showToast(err.message, true);
  }
}

async function loadWishlist() {
  const box = document.getElementById("wishlistBox");
  if (!currentUser || currentUser.role !== "buyer") {
    box.innerHTML = '<p class="muted">Login as a buyer to manage your wishlist.</p>';
    return;
  }
  try {
    const data = await api("/api/wishlist/");
    const items = data.items || [];
    if (!items.length) {
      box.innerHTML = '<p class="muted">Wishlist is empty. Tap Wish on any product.</p>';
      return;
    }
    box.innerHTML = `
      <table class="data-table">
        <thead><tr><th>Product</th><th>Shop</th><th>Price</th><th></th></tr></thead>
        <tbody>
          ${items
            .map(
              (i) => `
            <tr>
              <td>${escapeHtml(i.name)}</td>
              <td>${escapeHtml(i.shop_name)}</td>
              <td>${money(i.price)}</td>
              <td>
                <button type="button" class="btn secondary cart-from-wish" data-id="${i.product_id}">Add to cart</button>
                <button type="button" class="link-btn rm-wish" data-id="${i.product_id}">Remove</button>
              </td>
            </tr>`
            )
            .join("")}
        </tbody>
      </table>`;
    box.querySelectorAll(".rm-wish").forEach((btn) => {
      btn.onclick = async () => {
        try {
          await api("/api/wishlist/remove", {
            method: "POST",
            body: { product_id: Number(btn.dataset.id) },
          });
          showToast("Removed from wishlist");
          loadWishlist();
        } catch (err) {
          showToast(err.message, true);
        }
      };
    });
    box.querySelectorAll(".cart-from-wish").forEach((btn) => {
      btn.onclick = () => addToCart(Number(btn.dataset.id));
    });
  } catch (err) {
    box.innerHTML = `<p class="error">${err.message}</p>`;
  }
}

async function refreshCartBadge() {
  const badge = document.getElementById("cartBadge");
  if (!currentUser || currentUser.role !== "buyer") {
    badge.classList.add("hidden");
    return;
  }
  try {
    const data = await api("/api/cart/");
    const count = (data.items || []).reduce((s, i) => s + Number(i.quantity), 0);
    badge.textContent = String(count);
    badge.classList.toggle("hidden", count === 0);
  } catch {
    badge.classList.add("hidden");
  }
}

async function loadCart() {
  const box = document.getElementById("cartBox");
  const checkout = document.getElementById("checkoutBox");
  if (!currentUser || currentUser.role !== "buyer") {
    box.innerHTML = '<p class="muted">Login as a buyer to see your cart.</p>';
    checkout.classList.add("hidden");
    return;
  }
  try {
    const data = await api("/api/cart/");
    const items = data.items || [];
    if (!items.length) {
      box.innerHTML = '<p class="muted">Cart is empty. Add products from the catalog.</p>';
      checkout.classList.add("hidden");
      return;
    }
    box.innerHTML = `
      <table class="data-table">
        <thead><tr><th>Product</th><th>Shop</th><th>Qty</th><th>Price</th><th></th></tr></thead>
        <tbody>
          ${items
            .map(
              (i) => `
            <tr>
              <td>${escapeHtml(i.name)}</td>
              <td>${escapeHtml(i.shop_name)}</td>
              <td>
                <button type="button" class="qty-btn" data-id="${i.product_id}" data-q="${i.quantity - 1}">−</button>
                ${i.quantity}
                <button type="button" class="qty-btn" data-id="${i.product_id}" data-q="${i.quantity + 1}">+</button>
              </td>
              <td>${money(i.unit_price * i.quantity)}</td>
              <td><button type="button" class="link-btn rm-btn" data-id="${i.product_id}">Remove</button></td>
            </tr>`
            )
            .join("")}
        </tbody>
      </table>
      <p class="total-line">Total: <strong>${money(data.total)}</strong></p>
    `;
    checkout.classList.remove("hidden");
    box.querySelectorAll(".qty-btn").forEach((btn) => {
      btn.onclick = async () => {
        await api("/api/cart/update", {
          method: "POST",
          body: { product_id: Number(btn.dataset.id), quantity: Number(btn.dataset.q) },
        });
        loadCart();
        refreshCartBadge();
      };
    });
    box.querySelectorAll(".rm-btn").forEach((btn) => {
      btn.onclick = async () => {
        await api("/api/cart/remove", {
          method: "POST",
          body: { product_id: Number(btn.dataset.id) },
        });
        loadCart();
        refreshCartBadge();
      };
    });
  } catch (err) {
    box.innerHTML = `<p class="error">${err.message}</p>`;
  }
}

async function loadOrders() {
  const box = document.getElementById("ordersBox");
  if (!currentUser || currentUser.role !== "buyer") {
    box.innerHTML = '<p class="muted">Login as a buyer to view orders.</p>';
    return;
  }
  try {
    const data = await api("/api/orders/buyer");
    const orders = data.orders || [];
    if (!orders.length) {
      box.innerHTML = '<p class="muted">No orders yet.</p>';
      return;
    }
    box.innerHTML = orders
      .map(
        (o) => `
      <article class="order-card">
        <header>
          <strong>Order #${o.order_id}</strong>
          <span class="status ${o.status}">${o.status}</span>
          <span class="muted">${o.ordered_at || ""}</span>
        </header>
        <p>${money(o.total_amount)} · ${escapeHtml(o.payment_method || "")}
           ${o.discount_amount ? ` · discount ${money(o.discount_amount)}` : ""}</p>
        <ul>
          ${(o.items || [])
            .map(
              (it) => `
            <li>
              ${escapeHtml(it.product_name)} × ${it.quantity} — ${money(it.subtotal)}
              ${
                o.status === "delivered"
                  ? `<button type="button" class="link-btn refund-btn" data-item="${it.item_id}">Request refund</button>`
                  : ""
              }
            </li>`
            )
            .join("")}
        </ul>
      </article>`
      )
      .join("");

    box.querySelectorAll(".refund-btn").forEach((btn) => {
      btn.onclick = async () => {
        const reason = prompt("Refund reason?");
        if (!reason) return;
        try {
          await api("/api/orders/refund", {
            method: "POST",
            body: { order_item_id: Number(btn.dataset.item), reason },
          });
          showToast("Refund requested");
        } catch (err) {
          showToast(err.message, true);
        }
      };
    });
  } catch (err) {
    box.innerHTML = `<p class="error">${err.message}</p>`;
  }
}

function showPanel(name) {
  const target = name === "home" ? "products" : name;
  document.querySelectorAll("main > .panel").forEach((p) => {
    p.classList.toggle("hidden", p.id !== target);
  });
  if (target === "wishlist") loadWishlist();
  if (target === "cart") loadCart();
  if (target === "orders") loadOrders();
}

document.getElementById("searchBtn").onclick = () => loadProducts({ scroll: true });
document.getElementById("applyFilters").onclick = () => loadProducts({ scroll: true });
document.getElementById("clearFilters")?.addEventListener("click", clearFilters);
document.getElementById("sortSelect").onchange = () => loadProducts();
document.getElementById("categorySelect").onchange = () => loadProducts({ scroll: true });
document.getElementById("minPrice").addEventListener("change", () => loadProducts({ scroll: true }));
document.getElementById("maxPrice").addEventListener("change", () => loadProducts({ scroll: true }));
document.getElementById("searchInput").addEventListener("keydown", (e) => {
  if (e.key === "Enter") {
    e.preventDefault();
    loadProducts({ scroll: true });
  }
});

document.querySelectorAll("[data-panel]").forEach((a) => {
  a.addEventListener("click", (e) => {
    e.preventDefault();
    showPanel(a.dataset.panel);
    if (a.dataset.panel === "products") loadProducts();
  });
});

document.getElementById("loginOpenBtn")?.addEventListener("click", openAuth);
document.getElementById("heroDemoBtn").onclick = openAuth;
document.getElementById("authClose").onclick = () => document.getElementById("authDialog").close();
document.getElementById("detailClose").onclick = () => document.getElementById("detailDialog").close();

document.getElementById("authToggle").onclick = () => {
  authMode = authMode === "login" ? "register" : "login";
  syncAuthForm();
};

document.getElementById("authForm").onsubmit = async (e) => {
  e.preventDefault();
  const email = document.getElementById("authEmail").value.trim();
  const password = document.getElementById("authPassword").value;
  try {
    if (authMode === "login") {
      const data = await api("/api/auth/login", { method: "POST", body: { email, password } });
      currentUser = data.user;
    } else {
      const data = await api("/api/auth/register", {
        method: "POST",
        body: {
          email,
          password,
          name: document.getElementById("authName").value.trim(),
          role: document.getElementById("authRole").value,
        },
      });
      currentUser = data.user;
    }
    document.getElementById("authDialog").close();
    renderAuth();
    showToast(`Welcome, ${currentUser.name}`);
    if (currentUser.role === "admin") location.href = "/admin.html";
    else if (currentUser.role === "seller") location.href = "/seller.html";
  } catch (err) {
    showToast(err.message, true);
  }
};

document.getElementById("checkoutBtn").onclick = async () => {
  try {
    const data = await api("/api/orders/checkout", {
      method: "POST",
      body: {
        payment_method: document.getElementById("payMethod").value,
        shipping_address: {
          city: "Khulna",
          address: document.getElementById("shipAddr").value.trim(),
        },
        coupon_code: document.getElementById("couponCode").value.trim() || null,
      },
    });
    showToast(`Order #${data.order_id} placed · ${money(data.total)}`);
    refreshCartBadge();
    showPanel("orders");
  } catch (err) {
    showToast(err.message, true);
  }
};

(async function init() {
  await refreshUser();
  await loadCategories();
  await loadProducts();
})();
