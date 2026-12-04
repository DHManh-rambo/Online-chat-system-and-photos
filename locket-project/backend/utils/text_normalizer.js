// utils/text_normalizer.js
//
// Chuẩn hóa chuỗi để so khớp khi tìm kiếm.
// Ví dụ: "Nguyễn  Đức Anh" -> "nguyen duc anh"
//
// Phía Flutter sẽ có bản Dart làm y hệt để hai bên cho kết quả giống nhau.

// Bỏ dấu tiếng Việt, đổi đ -> d, về chữ thường, gom khoảng trắng thừa
function normalizeText(value) {
    return String(value ?? '')
        .normalize('NFD')
        .replace(/[\u0300-\u036f]/g, '') // bỏ dấu thanh, dấu mũ, dấu móc
        .replace(/[đĐ]/g, 'd') // "đ" không tách dấu được bằng NFD nên xử lý riêng
        .toLowerCase()
        .replace(/\s+/g, ' ')
        .trim();
}

module.exports = { normalizeText };