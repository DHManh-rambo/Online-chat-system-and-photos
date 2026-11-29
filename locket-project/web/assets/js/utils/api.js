import { getToken } from "../auth/auth.js";
import { API_BASE } from "./firebase_config.js";

export async function api(path, { method = "GET", body } = {}) {
    const headers = {
        Authorization: `Bearer ${await getToken()}`,
    };

    let payload;
    if (body instanceof FormData) {
        // Let the browser set the multipart boundary.
        payload = body;
    } else if (body !== undefined && body !== null) {
        headers["Content-Type"] = "application/json";
        payload = JSON.stringify(body);
    }

    const res = await fetch(API_BASE + path, { method, headers, body: payload });
    const json = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(json.message || `Lỗi ${res.status}`);
    return json;
}

// Chống chèn HTML khi hiển thị dữ liệu người dùng
export const esc = (s) =>
    String(s ?? "").replace(/[&<>"']/g, (c) => ({
        "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
    })[c]);
