let user = null;

async function boot() {
  const me = await api("/api/auth/me");
  user = me.user;
  renderAuth();
  if (user?.role === "admin") {
    document.getElementById("gate").classList.add("hidden");
    document.getElementById("app").classList.remove("hidden");
    loadOverview();
    loadRefunds();
    loadUsers();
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

async function loadOverview() {
  const data = await api("/api/admin/overview");
  const s = data.stats || {};
  document.getElementById("stats").innerHTML = [
    ["Users", s.users],
    ["Buyers", s.buyers],
    ["Sellers", s.sellers],
    ["Shops", s.shops],
    ["Products", s.products],
    ["Orders", s.orders],
    ["Pending refunds", s.pending_refunds],
    ["Delivered revenue", money(s.revenue)],
  ]
    .map(
      ([l, n]) => `
    <div class="stat"><div class="n">${n ?? 0}</div><div class="l">${l}</div></div>`
    )
    .join("");

  const orders = data.recent_orders || [];
  document.getElementById("recentOrders").innerHTML = orders.length
    ? `<table class="data-table"><thead><tr><th>ID</th><th>Buyer</th><th>Total</th><th>Status</th></tr></thead>
       <tbody>${orders
         .map(
           (o) => `<tr>
         <td>#${o.order_id}</td><td>${o.buyer_name}</td>
         <td>${money(o.total_amount)}</td>
         <td><span class="status ${o.status}">${o.status}</span></td>
       </tr>`
         )
         .join("")}</tbody></table>`
    : "<p class='muted'>No orders yet</p>";
}

async function loadRefunds() {
  const data = await api("/api/admin/refunds");
  const rows = data.refunds || [];
  const box = document.getElementById("refundsBox");
  if (!rows.length) {
    box.innerHTML = "<p class='muted'>No refund requests</p>";
    return;
  }
  box.innerHTML = `
    <table class="data-table">
      <thead>
        <tr><th>ID</th><th>Buyer</th><th>Product</th><th>Amount</th><th>Reason</th><th>Status</th><th></th></tr>
      </thead>
      <tbody>
        ${rows
          .map(
            (r) => `
          <tr>
            <td>#${r.refund_id}</td>
            <td>${r.buyer_name}</td>
            <td>${r.product_name}</td>
            <td>${money(r.refund_amount)}</td>
            <td>${r.reason || ""}</td>
            <td><span class="status ${r.status}">${r.status}</span></td>
            <td>
              ${
                r.status === "pending"
                  ? `<button class="btn ok" data-act="approved" data-id="${r.refund_id}">Approve</button>
                     <button class="btn danger" data-act="rejected" data-id="${r.refund_id}">Reject</button>`
                  : ""
              }
            </td>
          </tr>`
          )
          .join("")}
      </tbody>
    </table>`;

  box.querySelectorAll("button[data-act]").forEach((btn) => {
    btn.onclick = async () => {
      try {
        await api(`/api/admin/refunds/${btn.dataset.id}`, {
          method: "POST",
          body: { status: btn.dataset.act },
        });
        showToast(`Refund ${btn.dataset.act}`);
        loadRefunds();
        loadOverview();
      } catch (err) {
        showToast(err.message, true);
      }
    };
  });
}

async function loadUsers() {
  const data = await api("/api/admin/users");
  const box = document.getElementById("usersBox");
  box.innerHTML = `
    <table class="data-table">
      <thead><tr><th>ID</th><th>Name</th><th>Email</th><th>Role</th><th>Active</th><th></th></tr></thead>
      <tbody>
        ${(data.users || [])
          .map(
            (u) => `
          <tr>
            <td>${u.user_id}</td>
            <td>${u.name}</td>
            <td>${u.email}</td>
            <td>${u.role}</td>
            <td>${u.is_active ? "yes" : "no"}</td>
            <td>
              <button class="btn secondary" data-toggle="${u.user_id}">
                ${u.is_active ? "Deactivate" : "Activate"}
              </button>
            </td>
          </tr>`
          )
          .join("")}
      </tbody>
    </table>`;

  box.querySelectorAll("[data-toggle]").forEach((btn) => {
    btn.onclick = async () => {
      try {
        await api(`/api/admin/users/${btn.dataset.toggle}/toggle`, { method: "POST" });
        loadUsers();
      } catch (err) {
        showToast(err.message, true);
      }
    };
  });
}

document.querySelectorAll(".tabs button").forEach((btn) => {
  btn.onclick = () => {
    document.querySelectorAll(".tabs button").forEach((b) => b.classList.remove("active"));
    btn.classList.add("active");
    ["overview", "refunds", "users"].forEach((t) => {
      document.getElementById(`tab-${t}`).classList.toggle("hidden", t !== btn.dataset.tab);
    });
  };
});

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
    if (data.user.role !== "admin") {
      showToast("This account is not admin", true);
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
