let user = null;
let dash = null;

async function boot() {
  const me = await api("/api/auth/me");
  user = me.user;
  renderAuth();
  if (user && (user.role === "seller" || user.role === "admin")) {
    document.getElementById("gate").classList.add("hidden");
    document.getElementById("app").classList.remove("hidden");
    await loadDash();
    await loadFormOptions();
  }
}

function renderAuth() {
  const area = document.getElementById("authArea");
  if (!user) {
    area.innerHTML = `<button class="btn ghost" id="topLogin">Login</button>`;
    document.getElementById("topLogin").onclick = () =>
      document.getElementById("authDialog").showModal();
    return;
  }
  area.innerHTML = `
    <span class="user-chip">${user.name} · ${user.role}</span>
    <button class="btn ghost" id="logoutBtn">Logout</button>
  `;
  document.getElementById("logoutBtn").onclick = async () => {
    await api("/api/auth/logout", { method: "POST" });
    location.href = "/";
  };
}

async function loadDash() {
  dash = await api("/api/seller/dashboard");
  const shops = dash.shops || [];
  const products = dash.products || [];
  const low = dash.low_stock || [];
  const revTotal = (dash.revenues || []).reduce((s, r) => s + Number(r.revenue || 0), 0);

  document.getElementById("stats").innerHTML = [
    ["Shops", shops.length],
    ["Products", products.length],
    ["Low stock", low.length],
    ["Revenue (delivered)", money(revTotal)],
  ]
    .map(
      ([l, n]) =>
        `<div class="stat"><div class="n">${n}</div><div class="l">${l}</div></div>`
    )
    .join("");

  document.getElementById("tab-products").innerHTML = `
    <h3>Your products</h3>
    <table class="data-table">
      <thead><tr><th></th><th>Name</th><th>Shop</th><th>Price</th><th>Stock</th><th>Active</th><th></th></tr></thead>
      <tbody>
        ${products
          .map(
            (p) => `
          <tr>
            <td><img class="thumb" src="${productImage(p)}" alt=""></td>
            <td>${p.name}</td>
            <td>${p.shop_name}</td>
            <td>${money(p.price)}</td>
            <td>${p.stock_qty}${p.stock_qty <= 10 ? " ⚠" : ""}</td>
            <td>${p.is_active ? "yes" : "no"}</td>
            <td>
              <button class="btn secondary" data-stock="${p.product_id}" data-cur="${p.stock_qty}">+5 stock</button>
            </td>
          </tr>`
          )
          .join("") || "<tr><td colspan='7'>No products</td></tr>"}
      </tbody>
    </table>`;

  document.querySelectorAll("[data-stock]").forEach((btn) => {
    btn.onclick = async () => {
      const cur = Number(btn.dataset.cur);
      await api(`/api/seller/products/${btn.dataset.stock}`, {
        method: "POST",
        body: { stock_qty: cur + 5 },
      });
      showToast("Stock updated");
      loadDash();
    };
  });

  const orders = dash.orders || [];
  document.getElementById("tab-orders").innerHTML = `
    <h3>Incoming orders</h3>
    <table class="data-table">
      <thead><tr><th>ID</th><th>Buyer</th><th>Total</th><th>Status</th><th>Update</th></tr></thead>
      <tbody>
        ${orders
          .map(
            (o) => `
          <tr>
            <td>#${o.order_id}</td>
            <td>${o.buyer_name}</td>
            <td>${money(o.total_amount)}</td>
            <td><span class="status ${o.status}">${o.status}</span></td>
            <td>
              <select data-oid="${o.order_id}">
                ${["pending", "processing", "shipped", "delivered", "cancelled"]
                  .map(
                    (s) =>
                      `<option value="${s}" ${s === o.status ? "selected" : ""}>${s}</option>`
                  )
                  .join("")}
              </select>
            </td>
          </tr>`
          )
          .join("") || "<tr><td colspan='5'>No orders yet</td></tr>"}
      </tbody>
    </table>`;

  document.querySelectorAll("select[data-oid]").forEach((sel) => {
    sel.onchange = async () => {
      try {
        await api(`/api/orders/${sel.dataset.oid}/status`, {
          method: "POST",
          body: { status: sel.value },
        });
        showToast("Order status updated");
        loadDash();
      } catch (err) {
        showToast(err.message, true);
      }
    };
  });

  const monthly = dash.monthly_sales || [];
  const revenues = dash.revenues || [];
  document.getElementById("tab-analytics").innerHTML = `
    <h3>Shop revenue <span class="muted">(get_shop_revenue)</span></h3>
    <ul>
      ${revenues
        .map((r) => {
          const shop = shops.find((s) => s.shop_id === r.shop_id);
          return `<li><strong>${shop?.shop_name || "Shop " + r.shop_id}</strong>: ${money(r.revenue)}</li>`;
        })
        .join("") || "<li class='muted'>No revenue data</li>"}
    </ul>
    <h3 style="margin-top:1rem">Monthly sales <span class="muted">(mv_shop_monthly_sales)</span></h3>
    <table class="data-table">
      <thead><tr><th>Shop</th><th>Month</th><th>Orders</th><th>Revenue</th></tr></thead>
      <tbody>
        ${monthly
          .map(
            (m) => `
          <tr>
            <td>${m.shop_name}</td>
            <td>${m.sales_month || ""}</td>
            <td>${m.order_count}</td>
            <td>${money(m.monthly_revenue)}</td>
          </tr>`
          )
          .join("") || "<tr><td colspan='4'>No delivered monthly sales yet</td></tr>"}
      </tbody>
    </table>
    <h3 style="margin-top:1rem">Low stock alerts</h3>
    <ul>
      ${low.map((p) => `<li>${p.name} — ${p.stock_qty} left (${p.shop_name})</li>`).join("") ||
      "<li class='muted'>All good</li>"}
    </ul>
  `;
}

async function loadFormOptions() {
  const shops = await api("/api/seller/shops");
  const cats = await api("/api/products/categories");
  const shopSel = document.getElementById("shopSelect");
  const catSel = document.getElementById("catSelect");
  const couponShop = document.getElementById("couponShop");
  const shopOpts = (shops.shops || [])
    .map((s) => `<option value="${s.shop_id}">${s.shop_name}</option>`)
    .join("");
  shopSel.innerHTML = shopOpts;
  if (couponShop) couponShop.innerHTML = shopOpts;
  catSel.innerHTML = (cats.categories || [])
    .map((c) => `<option value="${c.category_id}">${c.name}</option>`)
    .join("");

  const exp = document.getElementById("couponExpiry");
  if (exp && !exp.value) {
    const d = new Date();
    d.setMonth(d.getMonth() + 3);
    exp.value = d.toISOString().slice(0, 10);
  }
  await loadCoupons();
}

async function loadCoupons() {
  const box = document.getElementById("couponList");
  if (!box) return;
  try {
    const data = await api("/api/seller/coupons");
    const rows = data.coupons || [];
    if (!rows.length) {
      box.innerHTML = "<p class='muted'>No coupons yet. Create one below.</p>";
      return;
    }
    box.innerHTML = `
      <table class="data-table">
        <thead><tr><th>Code</th><th>Shop</th><th>Type</th><th>Value</th><th>Min order</th><th>Expiry</th></tr></thead>
        <tbody>
          ${rows
            .map(
              (c) => `
            <tr>
              <td><strong>${c.code}</strong></td>
              <td>${c.shop_name}</td>
              <td>${c.discount_type}</td>
              <td>${c.discount_type === "percent" ? c.discount_value + "%" : money(c.discount_value)}</td>
              <td>${money(c.min_order_amount)}</td>
              <td>${String(c.expiry_date || "").slice(0, 10)}</td>
            </tr>`
            )
            .join("")}
        </tbody>
      </table>`;
  } catch (err) {
    box.innerHTML = `<p class="error">${err.message}</p>`;
  }
}

document.querySelectorAll(".tabs button").forEach((btn) => {
  btn.onclick = () => {
    document.querySelectorAll(".tabs button").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    ["products", "orders", "analytics", "coupons", "add"].forEach((t) => {
      document.getElementById(`tab-${t}`).classList.toggle("hidden", t !== btn.dataset.tab);
    });
    if (btn.dataset.tab === "coupons") loadCoupons();
  };
});

document.getElementById("couponForm").onsubmit = async (e) => {
  e.preventDefault();
  try {
    await api("/api/seller/coupons", {
      method: "POST",
      body: {
        shop_id: Number(document.getElementById("couponShop").value),
        code: document.getElementById("couponCode").value.trim(),
        discount_type: document.getElementById("couponType").value,
        discount_value: Number(document.getElementById("couponValue").value),
        min_order_amount: Number(document.getElementById("couponMin").value || 0),
        expiry_date: document.getElementById("couponExpiry").value,
      },
    });
    showToast("Coupon created");
    document.getElementById("couponCode").value = "";
    await loadCoupons();
  } catch (err) {
    showToast(err.message, true);
  }
};

document.getElementById("addForm").onsubmit = async (e) => {
  e.preventDefault();
  try {
    await api("/api/seller/products", {
      method: "POST",
      body: {
        shop_id: Number(document.getElementById("shopSelect").value),
        category_id: Number(document.getElementById("catSelect").value),
        name: document.getElementById("pName").value.trim(),
        price: Number(document.getElementById("pPrice").value),
        stock_qty: Number(document.getElementById("pStock").value),
        discount_pct: Number(document.getElementById("pDisc").value),
        description: document.getElementById("pDesc").value.trim(),
      },
    });
    showToast("Product created");
    e.target.reset();
    loadDash();
  } catch (err) {
    showToast(err.message, true);
  }
};

document.getElementById("loginBtn").onclick = () =>
  document.getElementById("authDialog").showModal();
document.getElementById("authClose").onclick = () =>
  document.getElementById("authDialog").close();

document.getElementById("authForm").onsubmit = async (e) => {
  e.preventDefault();
  try {
    const data = await api("/api/auth/login", {
      method: "POST",
      body: {
        email: document.getElementById("email").value.trim(),
        password: document.getElementById("password").value,
      },
    });
    if (data.user.role !== "seller" && data.user.role !== "admin") {
      showToast("Seller account required", true);
      await api("/api/auth/logout", { method: "POST" });
      return;
    }
    document.getElementById("authDialog").close();
    boot();
  } catch (err) {
    showToast(err.message, true);
  }
};

boot();
