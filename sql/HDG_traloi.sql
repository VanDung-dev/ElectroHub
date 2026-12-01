-- ============================================================================
-- ELECTROHUB - HỆ QUẢN TRỊ CƠ SỞ DỮ LIỆU (SQL SERVER 2022)
-- File: HDG_traloi.sql
-- ============================================================================

USE [ElectroHub_HDG];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =============================================================================
   CÂU 1 (1.0đ): Xây dựng cơ sở dữ liệu theo chủ đề đã đăng ký
   - Yêu cầu: Viết câu lệnh tạo bảng, tạo dữ liệu, thiết lập các ràng buộc
              và phải đặt tên cụ thể các ràng buộc.
   - Trả lời:
     + Toàn bộ phần tạo Database, tạo 11 bảng nghiệp vụ, đặt tên cụ thể ràng buộc
       (pk_*, fk_*, uq_*, ck_*, df_*), tạo index (ix_*), và nạp dữ liệu mẫu lớn
       được thực hiện trong file: HDG_database.sql (cùng thư mục).
     + Chủ đề: ElectroHub - Cửa hàng linh kiện điện tử/IoT.
     + Các bảng: users, products, vouchers, cart_items, orders, order_items,
       payments, refunds, product_images, newsletter_subscribers, email_campaigns.
     + Dữ liệu seed lớn, sinh theo lô bằng T-SQL: 500 users, 120 products, 20 vouchers,
       40000 orders, ~120000 order_items, 40000 payments, ~1200 refunds, 500 product_images,
       400 cart_items, 1000 newsletter_subscribers, 50 email_campaigns.
     + Ràng buộc đặt tên cụ thể ví dụ:
       pk_users, uq_users_email, ck_users_role, df_users_role,
       fk_orders_user, fk_order_items_order, ck_orders_status,
       pk_newsletter_subscribers, uq_newsletter_subscribers_email, ...
   ============================================================================= */
PRINT N'CÂU 1: Xem file HDG_database.sql (tạo DB, 11 bảng, ràng buộc tên cụ thể, seed data lớn).';
GO


/* =============================================================================
   CÂU 2 (1.0đ): Áp dụng được 2 RULE cho nghiệp vụ theo chủ đề
   - Yêu cầu: Áp dụng được 2 RULE.
   - Phân tích nghiệp vụ:
     + RULE 1 (rule_GiaKhongAm): Giá bán/giá khuyến mãi/giá chốt đơn không được âm.
       Áp dụng cho products.price, products.sale_price, order_items.price.
     + RULE 2 (rule_SoLuongMuaHopLe): Số lượng mua trong giỏ/chi tiết đơn phải từ 1..99.
       Áp dụng cho cart_items.qty, order_items.qty.
   - Ghi chú: Dùng RULE khi nhiều cột ở nhiều bảng cùng chia sẻ 1 ràng buộc miền giá trị.
              Gỡ các CHECK constraint trùng điều kiện trước khi bind để RULE trực tiếp kiểm soát.
   ============================================================================= */

-- RULE 1: Giá không âm
IF OBJECT_ID(N'dbo.rule_GiaKhongAm', N'R') IS NOT NULL
BEGIN
    BEGIN TRY EXEC sp_unbindrule 'dbo.products.price'; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY EXEC sp_unbindrule 'dbo.products.sale_price'; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY EXEC sp_unbindrule 'dbo.order_items.price'; END TRY BEGIN CATCH END CATCH;
    DROP RULE dbo.rule_GiaKhongAm;
END
GO

-- Gỡ CHECK trùng miền giá trị cho cột giá
IF OBJECT_ID(N'dbo.ck_products_price', N'C') IS NOT NULL
    ALTER TABLE dbo.products DROP CONSTRAINT ck_products_price;
IF OBJECT_ID(N'dbo.ck_order_items_price', N'C') IS NOT NULL
    ALTER TABLE dbo.order_items DROP CONSTRAINT ck_order_items_price;
GO

CREATE RULE dbo.rule_GiaKhongAm
AS @gia >= 0;
GO

EXEC sp_bindrule 'dbo.rule_GiaKhongAm', 'dbo.products.price';
EXEC sp_bindrule 'dbo.rule_GiaKhongAm', 'dbo.products.sale_price';
EXEC sp_bindrule 'dbo.rule_GiaKhongAm', 'dbo.order_items.price';
PRINT N'CÂU 2 - Đã tạo và bind rule_GiaKhongAm.';
GO

-- RULE 2: Số lượng mua hợp lệ 1..99
IF OBJECT_ID(N'dbo.rule_SoLuongMuaHopLe', N'R') IS NOT NULL
BEGIN
    BEGIN TRY EXEC sp_unbindrule 'dbo.cart_items.qty'; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY EXEC sp_unbindrule 'dbo.order_items.qty'; END TRY BEGIN CATCH END CATCH;
    DROP RULE dbo.rule_SoLuongMuaHopLe;
END
GO

-- Gỡ CHECK trùng miền giá trị cho cột số lượng
IF OBJECT_ID(N'dbo.ck_cart_items_qty', N'C') IS NOT NULL
    ALTER TABLE dbo.cart_items DROP CONSTRAINT ck_cart_items_qty;
IF OBJECT_ID(N'dbo.ck_order_items_qty', N'C') IS NOT NULL
    ALTER TABLE dbo.order_items DROP CONSTRAINT ck_order_items_qty;
GO

CREATE RULE dbo.rule_SoLuongMuaHopLe
AS @qty BETWEEN 1 AND 99;
GO

EXEC sp_bindrule 'dbo.rule_SoLuongMuaHopLe', 'dbo.cart_items.qty';
EXEC sp_bindrule 'dbo.rule_SoLuongMuaHopLe', 'dbo.order_items.qty';
PRINT N'CÂU 2 - Đã tạo và bind rule_SoLuongMuaHopLe.';
GO

-- Kiểm thử nhanh RULE (mong đợi lỗi do RULE bắt)
-- INSERT INTO dbo.products (slug, sku, name, price, stock)
-- VALUES ('test-rule-gia-am', 'T-RULE-1', N'Test giá âm', -1000, 1);
-- INSERT INTO dbo.cart_items (user_id, product_id, qty) VALUES (3, 1, 100);


/* =============================================================================
   CÂU 3 (2.0đ): Phân tích xây dựng 2 Trigger (có thể áp dụng cursor)
   - Yêu cầu: 2 trigger cho nghiệp vụ theo chủ đề.

   TRIGGER 1: trg_KiemTraVaTruTonKho
   - Bảng: dbo.order_items
   - Loại: AFTER INSERT
   - Nghiệp vụ: Khi thêm chi tiết đơn hàng, gom tổng số lượng đặt theo từng sản phẩm.
     + Nếu bất kỳ sản phẩm nào stock < tổng qty đặt: RAISERROR và ROLLBACK.
     + Nếu đủ: tự động trừ tổng stock trong dbo.products.
   - Ý nghĩa: Đảm bảo không bán vượt tồn kho (kể cả khi INSERT nhiều dòng cùng lúc).

   TRIGGER 2: trg_HoanKhoKhiHuyDonHang
   - Bảng: dbo.orders
   - Loại: AFTER UPDATE
   - Nghiệp vụ: Khi đơn hàng chuyển từ trạng thái khác sang 'cancelled':
     + Hoàn lại tổng stock cho tất cả sản phẩm trong order_items của các đơn vừa hủy.
     + Hoàn lại tổng số lượt dùng voucher tương ứng nếu đơn có voucher_code.
   - Ý nghĩa: Đảm bảo tồn kho và lượt voucher nhất quán khi hủy 1 hoặc nhiều đơn hàng.
   ============================================================================= */

-- TRIGGER 1
CREATE OR ALTER TRIGGER dbo.trg_KiemTraVaTruTonKho
ON dbo.order_items
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Gom tổng số lượng đặt theo từng sản phẩm trong lần INSERT
    ;WITH DatHang AS (
        SELECT product_id, SUM(qty) AS tong_dat
        FROM inserted
        GROUP BY product_id
    )
    SELECT TOP 1
        p.name AS TenSP, p.stock AS TonKho, d.tong_dat AS TongDat
    INTO #ThieuKho
    FROM DatHang d
    JOIN dbo.products p ON p.id = d.product_id
    WHERE p.stock < d.tong_dat;

    IF EXISTS (SELECT 1 FROM #ThieuKho)
    BEGIN
        DECLARE @TenSP NVARCHAR(200), @TonKho INT, @Dat INT;
        SELECT @TenSP = TenSP, @TonKho = TonKho, @Dat = TongDat FROM #ThieuKho;

        DECLARE @Msg NVARCHAR(400) = FORMATMESSAGE(
            N'Lỗi tồn kho: "%s" chỉ còn %d, không đủ cho tổng số lượng đặt %d.',
            @TenSP, @TonKho, @Dat
        );
        RAISERROR(@Msg, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Đủ hàng: trừ đúng tổng số lượng đặt
    ;WITH DatHang AS (
        SELECT product_id, SUM(qty) AS tong_dat
        FROM inserted
        GROUP BY product_id
    )
    UPDATE p
    SET p.stock = p.stock - d.tong_dat
    FROM dbo.products p
    JOIN DatHang d ON d.product_id = p.id;
END;
GO
PRINT N'CÂU 3 - Đã tạo trigger trg_KiemTraVaTruTonKho.';
GO

-- TRIGGER 2
CREATE OR ALTER TRIGGER dbo.trg_HoanKhoKhiHuyDonHang
ON dbo.orders
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(status)
        RETURN;

    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON i.id = d.id
        WHERE i.status = 'cancelled' AND d.status <> 'cancelled'
    )
        RETURN;

    -- Hoàn tồn kho theo tổng số lượng của tất cả đơn vừa bị hủy
    ;WITH HoanKho AS (
        SELECT oi.product_id, SUM(oi.qty) AS tong_hoan
        FROM dbo.order_items oi
        JOIN inserted i ON i.id = oi.order_id
        JOIN deleted d ON d.id = i.id
        WHERE i.status = 'cancelled' AND d.status <> 'cancelled'
        GROUP BY oi.product_id
    )
    UPDATE p
    SET p.stock = p.stock + h.tong_hoan
    FROM dbo.products p
    JOIN HoanKho h ON h.product_id = p.id;

    -- Hoàn lượt voucher theo tổng số đơn vừa hủy có dùng từng mã
    ;WITH HoanVoucher AS (
        SELECT i.voucher_code, COUNT(*) AS so_luot
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE i.status = 'cancelled'
          AND d.status <> 'cancelled'
          AND i.voucher_code IS NOT NULL
        GROUP BY i.voucher_code
    )
    UPDATE v
    SET v.qty_left = v.qty_left + hv.so_luot
    FROM dbo.vouchers v
    JOIN HoanVoucher hv ON hv.voucher_code = v.code;
END;
GO
PRINT N'CÂU 3 - Đã tạo trigger trg_HoanKhoKhiHuyDonHang.';
GO


/* =============================================================================
   CÂU 4 (2.0đ): Viết 2 store (có thể áp dụng cursor)
   - Yêu cầu: 2 stored procedure cho nghiệp vụ.

   STORE 1: sp_TaoDonHangTuGioHang
   - Nghiệp vụ: Chuyển giỏ hàng của user thành đơn hàng trong 1 transaction.
   - Các bước: kiểm tra giỏ/tồn kho, tính subtotal, áp voucher (UPDLOCK, ROWLOCK),
     tính VAT 10% + phí ship (miễn phí đơn >= 500.000đ), tạo order, tạo order_items,
     tạo payment, xóa giỏ.
   - Có xử lý lỗi bằng TRY/CATCH + ROLLBACK.

   STORE 2: sp_Cursor_BaoCaoTonKhoVaCanhBao
   - Nghiệp vụ: Duyệt từng sản phẩm bằng CURSOR, phân loại tồn kho và in cảnh báo.
   - Phân loại: Hết hàng (0), Sắp hết (1..19), An toàn (>=20).
   - Áp dụng CURSOR theo yêu cầu "có thể áp dụng cursor".
   ============================================================================= */

-- STORE 1: Tạo đơn hàng từ giỏ hàng (transaction)
CREATE OR ALTER PROCEDURE dbo.sp_TaoDonHangTuGioHang
    @UserId        INT,
    @Name          NVARCHAR(100),
    @Phone         VARCHAR(20),
    @AddressText   NVARCHAR(500),
    @PaymentMethod VARCHAR(32) = 'COD',
    @VoucherCode   VARCHAR(32) = NULL,
    @OrderId       INT OUTPUT,
    @OrderCode     VARCHAR(12) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.cart_items WHERE user_id = @UserId)
            RAISERROR(N'Giỏ hàng trống, không thể tạo đơn.', 16, 1);

        -- Kiểm tra tồn kho
        IF EXISTS (
            SELECT 1
            FROM dbo.cart_items ci
            JOIN dbo.products p ON p.id = ci.product_id
            WHERE ci.user_id = @UserId AND ci.qty > p.stock
        )
            RAISERROR(N'Có sản phẩm trong giỏ không đủ tồn kho.', 16, 1);

        -- Tính subtotal
        DECLARE @Subtotal INT = 0;
        SELECT @Subtotal = SUM(COALESCE(p.sale_price, p.price) * ci.qty)
        FROM dbo.cart_items ci
        JOIN dbo.products p ON p.id = ci.product_id
        WHERE ci.user_id = @UserId;

        -- Xử lý voucher
        DECLARE @Discount INT = 0;
        IF @VoucherCode IS NOT NULL AND LEN(LTRIM(RTRIM(@VoucherCode))) > 0
        BEGIN
            DECLARE @Percent INT, @MaxDiscount INT, @QtyLeft INT, @ExpiredAt DATETIME2;
            SELECT @Percent = [percent], @MaxDiscount = max_discount,
                   @QtyLeft = qty_left, @ExpiredAt = expired_at
            FROM dbo.vouchers WITH (UPDLOCK, ROWLOCK)
            WHERE code = @VoucherCode;

            IF @Percent IS NULL RAISERROR(N'Voucher không tồn tại.', 16, 1);
            IF @ExpiredAt <= SYSUTCDATETIME() RAISERROR(N'Voucher đã hết hạn.', 16, 1);
            IF @QtyLeft <= 0 RAISERROR(N'Voucher đã hết lượt dùng.', 16, 1);

            -- Tránh tràn INT khi nhân với đơn hàng giá trị lớn
            SET @Discount = CAST((CAST(@Subtotal AS BIGINT) * @Percent) / 100 AS INT);
            IF @Discount > @MaxDiscount SET @Discount = @MaxDiscount;
            IF @Discount > @Subtotal SET @Discount = @Subtotal;

            UPDATE dbo.vouchers SET qty_left = qty_left - 1 WHERE code = @VoucherCode;
        END

        DECLARE @Net INT = @Subtotal - @Discount;
        IF @Net < 0 SET @Net = 0;
        DECLARE @VAT INT = CAST((CAST(@Net AS BIGINT) * 10 + 50) / 100 AS INT);
        -- Đồng bộ quy tắc freeship >= 500.000đ như HDG_database.sql
        DECLARE @ShippingFee INT = CASE WHEN @Net >= 500000 THEN 0 ELSE 30000 END;
        DECLARE @Total INT = @Net + @VAT + @ShippingFee;

        -- Dùng 8 ký tự hex (tổng 11 ký tự, vừa VARCHAR(12)) để tránh trùng mã đơn
        SET @OrderCode = 'EH-' + UPPER(SUBSTRING(REPLACE(CONVERT(VARCHAR(36), NEWID()), '-', ''), 1, 8));
        DECLARE @AddressJSON NVARCHAR(MAX) = (
            SELECT @Name AS [name], @Phone AS [phone], @AddressText AS [address]
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
        );

        INSERT INTO dbo.orders (code, user_id, status, subtotal, discount, vat, shipping_fee, total, voucher_code, address)
        VALUES (@OrderCode, @UserId, 'pending', @Subtotal, @Discount, @VAT, @ShippingFee, @Total, @VoucherCode, @AddressJSON);

        SET @OrderId = SCOPE_IDENTITY();

        -- Tạo order_items (trigger trg_KiemTraVaTruTonKho sẽ tự kiểm tra/trừ kho)
        INSERT INTO dbo.order_items (order_id, product_id, price, qty)
        SELECT @OrderId, ci.product_id, COALESCE(p.sale_price, p.price), ci.qty
        FROM dbo.cart_items ci
        JOIN dbo.products p ON p.id = ci.product_id
        WHERE ci.user_id = @UserId;

        INSERT INTO dbo.payments (order_id, method, status, provider, currency, amount_minor)
        VALUES (@OrderId, @PaymentMethod, 'pending', LOWER(@PaymentMethod), 'VND', CAST(@Total AS BIGINT) * 100);

        DELETE FROM dbo.cart_items WHERE user_id = @UserId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        DECLARE @Err NVARCHAR(4000) = ERROR_MESSAGE();
        RAISERROR(@Err, 16, 1);
    END CATCH
END;
GO
PRINT N'CÂU 4 - Đã tạo stored procedure sp_TaoDonHangTuGioHang.';
GO

-- STORE 2: Cursor duyệt tồn kho và cảnh báo
CREATE OR ALTER PROCEDURE dbo.sp_Cursor_BaoCaoTonKhoVaCanhBao
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ProductId INT;
    DECLARE @Sku VARCHAR(32);
    DECLARE @Name NVARCHAR(200);
    DECLARE @Stock INT;
    DECLARE @TrangThai NVARCHAR(50);
    DECLARE @DemHetHang INT = 0;
    DECLARE @DemSapHet INT = 0;
    DECLARE @DemAnToan INT = 0;

    -- 1. Khai báo cursor
    DECLARE cur_TonKho CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, sku, name, stock
        FROM dbo.products
        ORDER BY stock ASC, id ASC;

    -- 2. Mở cursor
    OPEN cur_TonKho;

    -- 3. Đọc dòng đầu
    FETCH NEXT FROM cur_TonKho INTO @ProductId, @Sku, @Name, @Stock;

    -- 4. Duyệt từng dòng
    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @Stock <= 0
        BEGIN
            SET @TrangThai = N'HẾT HÀNG';
            SET @DemHetHang += 1;
        END
        ELSE IF @Stock < 20
        BEGIN
            SET @TrangThai = N'SẮP HẾT';
            SET @DemSapHet += 1;
        END
        ELSE
        BEGIN
            SET @TrangThai = N'AN TOÀN';
            SET @DemAnToan += 1;
        END

        PRINT FORMATMESSAGE(N'[%-8s] ID=%d | SKU=%s | Tồn=%d | %s',
            @TrangThai, @ProductId, @Sku, @Stock, @Name);

        FETCH NEXT FROM cur_TonKho INTO @ProductId, @Sku, @Name, @Stock;
    END

    -- 5. Đóng cursor
    CLOSE cur_TonKho;
    -- 6. Giải phóng cursor
    DEALLOCATE cur_TonKho;

    PRINT FORMATMESSAGE(N'Tổng kết: Hết hàng=%d, Sắp hết=%d, An toàn=%d',
        @DemHetHang, @DemSapHet, @DemAnToan);
END;
GO
PRINT N'CÂU 4 - Đã tạo stored procedure sp_Cursor_BaoCaoTonKhoVaCanhBao.';
GO


/* =============================================================================
   CÂU 5 (2.0đ): 2 câu lệnh truy vấn tra cứu 3 bảng (có điều kiện ở từng bảng)
   Quy trình: Câu cơ bản -> Cây cơ bản -> Cây tối ưu (Heuristic) -> Câu tối ưu
   ============================================================================= */

-- =============================================================================
-- TRUY VẤN 1: Tra cứu đơn hàng đã hoàn tất và đã thanh toán của khách hàng
--             trong tháng 11/2026
-- 3 bảng liên hệ: orders (o) - users (u) - payments (p)
-- Điều kiện ở từng bảng:
--   + orders (o):   o.status = 'done' AND o.created_at >= '2026-11-01' AND o.created_at < '2026-12-01'
--   + users (u):    u.role = 'customer'
--   + payments (p): p.status = 'paid'
-- =============================================================================

/* 5.1.A - CÂU LỆNH TRUY VẤN CƠ BẢN */
SELECT
    o.code       AS MaDonHang,
    u.name       AS TenKhachHang,
    u.email      AS Email,
    o.created_at AS NgayDat,
    o.total      AS TongTien,
    p.method     AS PhuongThucTT,
    p.paid_at    AS NgayThanhToan
FROM dbo.orders o, dbo.users u, dbo.payments p
WHERE o.user_id = u.id
  AND p.order_id = o.id
  AND u.role = 'customer'
  AND o.status = 'done'
  AND o.created_at >= '2026-11-01'
  AND o.created_at <  '2026-12-01'
  AND p.status = 'paid';
GO

/* 5.1.B - BIỂU THỨC ĐẠI SỐ QUAN HỆ & CÂY CƠ BẢN (cây nhị phân)
   Biểu thức:
   Π o.code, u.name, u.email, o.created_at, o.total, p.method, p.paid_at (
       σ o.user_id=u.id ∧ p.order_id=o.id ∧ u.role='customer' ∧ o.status='done'
         ∧ o.created_at>='2026-11-01' ∧ o.created_at<'2026-12-01' ∧ p.status='paid' (
           (orders × users) × payments
       )
   )

   Cây cơ bản:
                  Π o.code, u.name, u.email, o.created_at, o.total, p.method, p.paid_at
                                           |
                  σ o.user_id=u.id ∧ p.order_id=o.id ∧ u.role='customer' ∧ o.status='done'
                    ∧ o.created_at>='2026-11-01' ∧ o.created_at<'2026-12-01' ∧ p.status='paid'
                                           |
                                          (×)
                                         /   \
                                       (×)   payments
                                      /   \
                                  orders  users
*/

/* 5.1.C - CÂY TỐI ƯU (áp dụng thuật toán Heuristic 7 bước)
   - B1-B2: Tách phép chọn σ và đẩy xuống sát các quan hệ lá (orders, users, payments).
   - B3:    Sắp xếp nhánh có số dòng lọc ít nhất lên trước (orders tháng 11/2026 chỉ ~1.400 dòng).
   - B4:    Gom cặp (σ_join, ×) thành phép kết nối ⋈.
   - B5-B7: Đẩy phép chiếu Π xuống sát lá, chỉ giữ thuộc tính cần xuất và thuộc tính kết nối.

   Cây tối ưu:
                  Π o.code, u.name, u.email, o.created_at, o.total, p.method, p.paid_at
                                           |
                                     ⋈ (o.id = p.order_id)
                                     /                   \
                Π o.id, o.code, o.created_at,             Π order_id, method, paid_at
                  o.total, u.name, u.email                          |
                            |                             σ status = 'paid'
                   ⋈ (o.user_id = u.id)                             |
                   /                  \                         payments
   Π id, code, user_id,        Π id, name, email
     created_at, total                 |
            |                  σ role = 'customer'
   σ status='done' ∧                   |
     created_at>='2026-11-01' ∧      users
     created_at<'2026-12-01'
            |
         orders
*/

/* 5.1.D - CÂU LỆNH TRUY VẤN TỐI ƯU (viết từ cây tối ưu bằng Subquery trong FROM) */
SELECT
    o.code       AS MaDonHang,
    u.name       AS TenKhachHang,
    u.email      AS Email,
    o.created_at AS NgayDat,
    o.total      AS TongTien,
    p.method     AS PhuongThucTT,
    p.paid_at    AS NgayThanhToan
FROM (
    SELECT id, code, user_id, created_at, total
    FROM dbo.orders
    WHERE status = 'done'
      AND created_at >= '2026-11-01'
      AND created_at <  '2026-12-01'
) AS o
INNER JOIN (
    SELECT id, name, email
    FROM dbo.users
    WHERE role = 'customer'
) AS u ON o.user_id = u.id
INNER JOIN (
    SELECT order_id, method, paid_at
    FROM dbo.payments
    WHERE status = 'paid'
) AS p ON p.order_id = o.id;
GO


-- =============================================================================
-- TRUY VẤN 2: Tra cứu chi tiết đơn hàng hoàn tất mua từ 2 sản phẩm trở lên
--             đối với các sản phẩm có giá niêm yết từ 500.000đ trở lên
-- 3 bảng liên hệ: products (pr) - order_items (oi) - orders (o)
-- Điều kiện ở từng bảng:
--   + products (pr):    pr.price >= 500000
--   + order_items (oi): oi.qty >= 2
--   + orders (o):       o.status = 'done'
-- =============================================================================

/* 5.2.A - CÂU LỆNH TRUY VẤN CƠ BẢN */
SELECT
    o.code       AS MaDonHang,
    o.created_at AS NgayDat,
    pr.sku       AS MaSKU,
    pr.name      AS TenSanPham,
    oi.price     AS GiaBan,
    oi.qty       AS SoLuong
FROM dbo.products pr, dbo.order_items oi, dbo.orders o
WHERE pr.id = oi.product_id
  AND oi.order_id = o.id
  AND pr.price >= 500000
  AND oi.qty >= 2
  AND o.status = 'done';
GO

/* 5.2.B - BIỂU THỨC ĐẠI SỐ QUAN HỆ & CÂY CƠ BẢN (cây nhị phân)
   Biểu thức:
   Π o.code, o.created_at, pr.sku, pr.name, oi.price, oi.qty (
       σ pr.id=oi.product_id ∧ oi.order_id=o.id ∧ pr.price>=500000 ∧ oi.qty>=2 ∧ o.status='done' (
           (products × order_items) × orders
       )
   )

   Cây cơ bản:
                  Π o.code, o.created_at, pr.sku, pr.name, oi.price, oi.qty
                                           |
                  σ pr.id=oi.product_id ∧ oi.order_id=o.id
                    ∧ pr.price>=500000 ∧ oi.qty>=2 ∧ o.status='done'
                                           |
                                          (×)
                                         /   \
                                       (×)   orders
                                      /   \
                               products  order_items
*/

/* 5.2.C - CÂY TỐI ƯU (áp dụng thuật toán Heuristic 7 bước)
   - B1-B2: Tách và đẩy σ xuống từng bảng lá.
   - B3:    products sau khi lọc price >= 500000 chỉ còn 12 dòng -> kết nối với order_items trước
            để giảm tối đa tập trung gian trước khi nối với orders.
   - B4:    Chuyển (σ_join, ×) thành ⋈.
   - B5-B7: Đẩy phép chiếu Π xuống sát lá.

   Cây tối ưu:
                  Π o.code, o.created_at, pr.sku, pr.name, oi.price, oi.qty
                                           |
                                    ⋈ (oi.order_id = o.id)
                                    /                    \
             Π oi.order_id, pr.sku, pr.name,         Π id, code, created_at
                   oi.price, oi.qty                            |
                           |                         σ status = 'done'
                 ⋈ (pr.id = oi.product_id)                     |
                 /                       \                   orders
        Π id, sku, name        Π order_id, product_id,
               |                    price, qty
        σ price >= 500000               |
               |                  σ qty >= 2
           products                     |
                                   order_items
*/

/* 5.2.D - CÂU LỆNH TRUY VẤN TỐI ƯU (viết từ cây tối ưu bằng Subquery trong FROM) */
SELECT
    o.code       AS MaDonHang,
    o.created_at AS NgayDat,
    pr.sku       AS MaSKU,
    pr.name      AS TenSanPham,
    oi.price     AS GiaBan,
    oi.qty       AS SoLuong
FROM (
    SELECT id, sku, name
    FROM dbo.products
    WHERE price >= 500000
) AS pr
INNER JOIN (
    SELECT order_id, product_id, price, qty
    FROM dbo.order_items
    WHERE qty >= 2
) AS oi ON pr.id = oi.product_id
INNER JOIN (
    SELECT id, code, created_at
    FROM dbo.orders
    WHERE status = 'done'
) AS o ON oi.order_id = o.id;
GO

PRINT N'=== HOÀN TẤT HDG_traloi.sql: ĐÃ TRẢ LỜI CÂU 1-5 ===';
GO