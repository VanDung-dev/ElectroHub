-- ============================================================================
-- ELECTROHUB - HỆ QUẢN TRỊ CƠ SỞ DỮ LIỆU (SQL SERVER 2022)
-- File: HDG_traloi.sql
-- Mục đích: Script trả lời đầy đủ Câu 1 - Câu 5 theo test.md và hướng dẫn báo cáo
--           (không sử dụng Generate Scripts).
-- Hướng dẫn chạy:
--   1. Chạy HDG_database.sql trước để khởi tạo CSDL ElectroHub_HDG và dữ liệu mẫu.
--   2. Nhấn F5 để chạy toàn bộ script tạo Rule, Trigger, Stored Procedure và Truy vấn.
--   3. Các khối KIỂM THỬ (TEST CASES) được đặt trong comment /* ... */ để tránh làm
--      dừng script khi chạy toàn bộ; khi cần chụp ảnh minh chứng báo cáo, chỉ cần
--      quét khối các dòng lệnh bên trong và nhấn F5.
-- ============================================================================

USE [ElectroHub_HDG];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* =============================================================================
   CÂU 1 (1.0đ): Xây dựng cơ sở dữ liệu theo chủ đề đã đăng ký
   - Yêu cầu: Viết câu lệnh tạo bảng, tạo dữ liệu, thiết lập các ràng buộc
              và phải đặt tên cụ thể (tường minh) các ràng buộc.
   - Trả lời:
     + Toàn bộ phần tạo Database, tạo 11 bảng nghiệp vụ, đặt tên cụ thể ràng buộc
       (pk_*, fk_*, uq_*, ck_*, df_*), tạo index (ix_*), và nạp dữ liệu mẫu lớn
       được thực hiện trong file: HDG_database.sql (cùng thư mục).
     + Chủ đề: ElectroHub - Cửa hàng linh kiện điện tử / IoT.
     + Các bảng: users, products, vouchers, cart_items, orders, order_items,
       payments, refunds, product_images, newsletter_subscribers, email_campaigns.
     + Quy mô dữ liệu mẫu: 500 users, 120 products, 21 vouchers, 40.001 orders,
       ~120.000 order_items, 40.001 payments, ~1.200 refunds, 500 product_images,
       400 cart_items, 1.000 newsletter_subscribers, 50 email_campaigns.
   ============================================================================= */
PRINT N'CÂU 1: Xem file HDG_database.sql (tạo DB, 11 bảng, ràng buộc đặt tên tường minh, seed data).';
GO


/* =============================================================================
   CÂU 2 (1.0đ): Áp dụng 02 RULE cho nghiệp vụ theo chủ đề
   - Phân tích nghiệp vụ:
     + RULE 1 (rule_GiaKhongAm): Giá bán / giá khuyến mãi / giá chốt đơn không được âm.
       Áp dụng cho: products.price, products.sale_price, order_items.price.
     + RULE 2 (rule_TrangThaiDonHangHopLe): Trạng thái đơn thuộc tập
       'pending', 'confirmed', 'shipping', 'done', 'cancelled'. Áp dụng cho: orders.status.
   - Lý do dùng RULE: RULE 1 tái sử dụng cùng miền giá trị cho nhiều cột giá.
     RULE 2 minh họa kiểm tra theo danh sách trạng thái hợp lệ. Các CHECK trùng
     miền giá trị được gỡ để minh chứng lỗi Msg 513 do RULE kiểm soát.
   ============================================================================= */

-- 2.1. RULE 1: rule_GiaKhongAm (Giá không âm)
IF OBJECT_ID(N'dbo.rule_GiaKhongAm', N'R') IS NOT NULL
BEGIN
    BEGIN TRY EXEC sp_unbindrule 'dbo.products.price'; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY EXEC sp_unbindrule 'dbo.products.sale_price'; END TRY BEGIN CATCH END CATCH;
    BEGIN TRY EXEC sp_unbindrule 'dbo.order_items.price'; END TRY BEGIN CATCH END CATCH;
    DROP RULE dbo.rule_GiaKhongAm;
END
GO

-- Gỡ CHECK trùng miền giá trị cho các cột giá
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

-- 2.2. RULE 2: rule_TrangThaiDonHangHopLe (Danh sách trạng thái đơn hàng)
DECLARE @StatusRuleId INT = OBJECT_ID(N'dbo.rule_TrangThaiDonHangHopLe', N'R');
IF @StatusRuleId IS NOT NULL
BEGIN
    -- Duy trì kiểm tra trạng thái trong lúc tạo lại RULE.
    IF OBJECT_ID(N'dbo.ck_orders_status', N'C') IS NULL
        ALTER TABLE dbo.orders WITH CHECK ADD CONSTRAINT ck_orders_status
            CHECK (status IN ('pending', 'confirmed', 'shipping', 'done', 'cancelled'));

    IF EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID(N'dbo.orders') AND name = N'status'
          AND rule_object_id = @StatusRuleId
    )
        EXEC sys.sp_unbindrule N'dbo.orders.status';

    DROP RULE dbo.rule_TrangThaiDonHangHopLe;
END;
GO

CREATE RULE dbo.rule_TrangThaiDonHangHopLe
AS @status IN ('pending', 'confirmed', 'shipping', 'done', 'cancelled');
GO

DECLARE @BindResult INT;
EXEC @BindResult = sys.sp_bindrule N'dbo.rule_TrangThaiDonHangHopLe', N'dbo.orders.status';
IF @BindResult <> 0
    THROW 51002, N'Không thể gắn RULE trạng thái vào dbo.orders.status.', 1;

IF OBJECT_ID(N'dbo.ck_orders_status', N'C') IS NOT NULL
    ALTER TABLE dbo.orders DROP CONSTRAINT ck_orders_status;

PRINT N'CÂU 2 - Đã tạo và bind rule_TrangThaiDonHangHopLe.';
GO

/* --- KIỂM THỬ CÂU 2 (Quét khối từng kịch bản bên dưới và nhấn F5) ---

-- [RULE 1 - Kịch bản 1: HỢP LỆ] Thêm sản phẩm với giá = 150000 (>= 0)
INSERT INTO dbo.products (slug, sku, name, price, stock)
VALUES ('test-rule-gia-hop-le', 'T-RULE-OK', N'Module Test Giá Hợp Lệ', 150000, 10);
SELECT id, sku, name, price, stock FROM dbo.products WHERE sku = 'T-RULE-OK';
-- Dọn dữ liệu test sau khi chụp ảnh:
DELETE FROM dbo.products WHERE sku = 'T-RULE-OK';

-- [RULE 1 - Kịch bản 2: VI PHẠM] Thêm sản phẩm với giá âm (-1000) -> Mong đợi lỗi Msg 513
INSERT INTO dbo.products (slug, sku, name, price, stock)
VALUES ('test-rule-gia-am', 'T-RULE-ERR', N'Module Test Giá Âm', -1000, 10);

-- [RULE 2 - Kịch bản 1: HỢP LỆ] Thêm đơn thử với trạng thái 'pending'
BEGIN TRANSACTION;
INSERT INTO dbo.orders (code, user_id, status, subtotal, vat, total, address)
VALUES ('HDG-RULE-OK', 6, 'pending', 150000, 15000, 195000, N'Địa chỉ kiểm thử');
SELECT id, code, status FROM dbo.orders WHERE code = 'HDG-RULE-OK';
ROLLBACK TRANSACTION;

-- [RULE 2 - Kịch bản 2: VI PHẠM] Thêm đơn thử với trạng thái 'invalid' -> Mong đợi lỗi Msg 513
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.orders (code, user_id, status, subtotal, vat, total, address)
    VALUES ('HDG-RULE-ERR', 6, 'invalid', 150000, 15000, 195000, N'Địa chỉ kiểm thử');
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

*/


/* =============================================================================
   CÂU 3 (2.0đ): Phân tích xây dựng 02 TRIGGER (áp dụng CURSOR)
   - TRIGGER 1: trg_KiemTraVaTruTonKho (Bảng dbo.order_items, AFTER INSERT)
     + Áp dụng CURSOR duyệt từng dòng trong bảng ảo INSERTED để xử lý an toàn
       thao tác chèn nhiều dòng cùng lúc (Multi-row INSERT).
     + Kiểm tra tồn kho của từng sản phẩm; nếu không đủ thì RAISERROR, ROLLBACK
       toàn bộ giao dịch, đóng và giải phóng cursor. Nếu đủ thì trừ tồn kho.

   - TRIGGER 2: trg_HoanKhoKhiHuyDonHang (Bảng dbo.orders, AFTER UPDATE)
     + Chặn nghiệp vụ bất hợp lệ: Không cho phép hủy đơn hàng đã hoàn tất
       (status từ 'done' -> 'cancelled'), gọi RAISERROR và ROLLBACK.
     + Khi đơn hàng chuyển hợp lệ sang 'cancelled' (từ pending/confirmed/shipping):
       tự động hoàn lại tổng tồn kho theo order_items và hoàn lượt voucher.
   ============================================================================= */

-- 3.1. TRIGGER 1: Kiểm tra và trừ tồn kho khi thêm chi tiết đơn (Dùng CURSOR)
CREATE OR ALTER TRIGGER dbo.trg_KiemTraVaTruTonKho
ON dbo.order_items
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ProductId INT;
    DECLARE @Qty       INT;
    DECLARE @TenSP     NVARCHAR(200);
    DECLARE @TonKho    INT;

    -- Khai báo CURSOR duyệt từng dòng vừa chèn trong bảng ảo INSERTED
    DECLARE cur_ChiTietDon CURSOR LOCAL FAST_FORWARD FOR
        SELECT product_id, qty
        FROM inserted;

    OPEN cur_ChiTietDon;
    FETCH NEXT FROM cur_ChiTietDon INTO @ProductId, @Qty;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Lấy thông tin tồn kho hiện tại của sản phẩm
        SELECT @TenSP = name, @TonKho = stock
        FROM dbo.products
        WHERE id = @ProductId;

        -- Nếu không đủ tồn kho -> Báo lỗi, hủy toàn bộ giao dịch và giải phóng cursor
        IF @TonKho < @Qty
        BEGIN
            DECLARE @Msg NVARCHAR(400) = FORMATMESSAGE(
                N'Lỗi tồn kho: Sản phẩm "%s" (ID=%d) chỉ còn %d, không đủ cho số lượng đặt %d.',
                @TenSP, @ProductId, @TonKho, @Qty
            );
            CLOSE cur_ChiTietDon;
            DEALLOCATE cur_ChiTietDon;
            RAISERROR(@Msg, 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Đủ hàng -> Trừ tồn kho ngay (đảm bảo kiểm tra chính xác nếu INSERT nhiều dòng trùng product_id)
        UPDATE dbo.products
        SET stock = stock - @Qty
        WHERE id = @ProductId;

        FETCH NEXT FROM cur_ChiTietDon INTO @ProductId, @Qty;
    END

    CLOSE cur_ChiTietDon;
    DEALLOCATE cur_ChiTietDon;
END;
GO
PRINT N'CÂU 3 - Đã tạo trigger trg_KiemTraVaTruTonKho (có sử dụng CURSOR).';
GO

-- 3.2. TRIGGER 2: Kiểm tra điều kiện hủy đơn, hoàn kho và hoàn lượt voucher
CREATE OR ALTER TRIGGER dbo.trg_HoanKhoKhiHuyDonHang
ON dbo.orders
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(status)
        RETURN;

    -- 1. Chặn hủy đơn hàng đã hoàn tất (kịch bản vi phạm nghiệp vụ)
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON i.id = d.id
        WHERE i.status = 'cancelled' AND d.status = 'done'
    )
    BEGIN
        RAISERROR(N'Lỗi nghiệp vụ: Không thể hủy đơn hàng đã hoàn tất (status = done)!', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- 2. Chỉ xử lý hoàn kho/voucher khi có đơn chuyển hợp lệ sang 'cancelled'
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

    -- Hoàn lượt voucher theo tổng số đơn vừa hủy có sử dụng voucher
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

/* --- KIỂM THỬ CÂU 3 (Quét khối từng bước bên dưới và nhấn F5) ---

-- =============================================================================
-- TEST TRIGGER 1: trg_KiemTraVaTruTonKho (Dùng sản phẩm ID=3 có tồn kho ban đầu = 12)
-- =============================================================================
-- Bước 1: Kiểm tra trạng thái tồn kho ban đầu
SELECT id, sku, name, stock FROM dbo.products WHERE id = 3;

-- Bước 2 (Kịch bản HỢP LỆ): Thêm chi tiết đơn mua 2 cái (<= 12) -> Tồn kho giảm từ 12 xuống 10
INSERT INTO dbo.order_items (order_id, product_id, price, qty)
VALUES (1, 3, 238000, 2);
SELECT id, sku, name, stock FROM dbo.products WHERE id = 3;

-- Bước 3 (Kịch bản VI PHẠM): Thêm chi tiết đơn mua 50 cái (nằm trong giới hạn 1..99 nhưng vượt tồn kho 10)
-- Mong đợi: RAISERROR báo thiếu kho màu đỏ, ROLLBACK, tồn kho giữ nguyên 10
INSERT INTO dbo.order_items (order_id, product_id, price, qty)
VALUES (1, 3, 238000, 50);
SELECT id, sku, name, stock FROM dbo.products WHERE id = 3;

-- =============================================================================
-- TEST TRIGGER 2: trg_HoanKhoKhiHuyDonHang
-- =============================================================================
-- Bước 1 và 2: Chạy cùng một khối từ DECLARE đến ROLLBACK để so sánh trước và sau khi hủy.
DECLARE @PendingOrderId INT = (
    SELECT o.id
    FROM dbo.orders o
    JOIN dbo.vouchers v ON v.code = o.voucher_code
    WHERE o.code = 'HDG-TRG2' AND o.status = 'pending'
      AND EXISTS (SELECT 1 FROM dbo.order_items oi WHERE oi.order_id = o.id)
);
IF @PendingOrderId IS NULL
    THROW 51001, N'Thiếu đơn mẫu HDG-TRG2 ở trạng thái pending, chi tiết đơn hoặc voucher. Hãy kiểm tra dữ liệu trong HDG_database.sql.', 1;

BEGIN TRANSACTION;

-- Bước 1: Xem tồn kho và lượt voucher trước khi hủy đơn mẫu.
SELECT id, code, status, voucher_code FROM dbo.orders WHERE id = @PendingOrderId;
SELECT oi.order_id, oi.product_id, oi.qty, p.stock AS TonTruocHuy
FROM dbo.order_items oi
JOIN dbo.products p ON p.id = oi.product_id
WHERE oi.order_id = @PendingOrderId;
SELECT v.code, v.qty_left AS LuotVoucherTruocHuy
FROM dbo.vouchers v
JOIN dbo.orders o ON o.voucher_code = v.code
WHERE o.id = @PendingOrderId;

-- Bước 2 (Kịch bản HỢP LỆ): Đơn chuyển sang 'cancelled', tồn kho tăng 2 và voucher tăng từ 0 lên 1.
UPDATE dbo.orders SET status = 'cancelled' WHERE id = @PendingOrderId;

SELECT id, code, status, voucher_code FROM dbo.orders WHERE id = @PendingOrderId;
SELECT oi.order_id, oi.product_id, oi.qty, p.stock AS TonSauHuy
FROM dbo.order_items oi
JOIN dbo.products p ON p.id = oi.product_id
WHERE oi.order_id = @PendingOrderId;
SELECT v.code, v.qty_left AS LuotVoucherSauHuy
FROM dbo.vouchers v
JOIN dbo.orders o ON o.voucher_code = v.code
WHERE o.id = @PendingOrderId;

-- Khôi phục dữ liệu mẫu để có thể chạy lại kịch bản.
ROLLBACK TRANSACTION;
GO

-- Bước 3 (Kịch bản VI PHẠM): Cố tình hủy 1 đơn hàng đã hoàn tất (status = 'done')
-- Mong đợi: RAISERROR màu đỏ, ROLLBACK, trạng thái đơn vẫn là 'done'
DECLARE @DoneOrderId INT = (SELECT TOP 1 id FROM dbo.orders WHERE status = 'done' ORDER BY id);
UPDATE dbo.orders SET status = 'cancelled' WHERE id = @DoneOrderId;
SELECT id, code, status FROM dbo.orders WHERE id = @DoneOrderId;

*/


/* =============================================================================
   CÂU 4 (2.0đ): Viết 02 STORED PROCEDURE (INPUT, OUTPUT, TRANSACTION, CURSOR)
   - STORE 1: sp_TaoDonHangTuGioHang
     + Chuyển giỏ hàng của khách hàng thành đơn hàng trong 1 giao tác (TRANSACTION).
     + Có tham số INPUT, OUTPUT (@OrderId, @OrderCode), xử lý lỗi TRY/CATCH + ROLLBACK,
       khóa dòng voucher (UPDLOCK, ROWLOCK), miễn phí ship đơn >= 500.000đ, VAT 10%.

   - STORE 2: sp_Cursor_BaoCaoTonKhoVaCanhBao
     + Có tham số INPUT (@NguongSapHet INT = 20) và OUTPUT (@TongCanhBao INT OUTPUT).
     + Dùng CURSOR duyệt toàn bộ sản phẩm, phân loại: Hết hàng (0), Sắp hết (1..@NguongSapHet-1),
       An toàn (>= @NguongSapHet) và in báo cáo cảnh báo.
   ============================================================================= */

-- 4.1. STORE 1: Tạo đơn hàng từ giỏ hàng (Transaction + TRY/CATCH + OUTPUT)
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

        -- Kiểm tra tồn kho toàn bộ mặt hàng trong giỏ
        IF EXISTS (
            SELECT 1
            FROM dbo.cart_items ci
            JOIN dbo.products p ON p.id = ci.product_id
            WHERE ci.user_id = @UserId AND ci.qty > p.stock
        )
            RAISERROR(N'Có sản phẩm trong giỏ không đủ tồn kho.', 16, 1);

        -- Tính tạm tính (subtotal)
        DECLARE @Subtotal INT = 0;
        SELECT @Subtotal = SUM(COALESCE(p.sale_price, p.price) * ci.qty)
        FROM dbo.cart_items ci
        JOIN dbo.products p ON p.id = ci.product_id
        WHERE ci.user_id = @UserId;

        -- Kiểm tra và áp dụng voucher (có khóa dòng chống tranh chấp)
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

            -- Ép kiểu BIGINT trước khi nhân để tránh tràn INT với đơn hàng giá trị lớn
            SET @Discount = CAST((CAST(@Subtotal AS BIGINT) * @Percent) / 100 AS INT);
            IF @Discount > @MaxDiscount SET @Discount = @MaxDiscount;
            IF @Discount > @Subtotal SET @Discount = @Subtotal;

            UPDATE dbo.vouchers SET qty_left = qty_left - 1 WHERE code = @VoucherCode;
        END

        DECLARE @Net INT = @Subtotal - @Discount;
        IF @Net < 0 SET @Net = 0;
        DECLARE @VAT INT = CAST((CAST(@Net AS BIGINT) * 10 + 50) / 100 AS INT);
        -- Miễn phí vận chuyển cho đơn từ 500.000đ (đồng bộ với HDG_database.sql)
        DECLARE @ShippingFee INT = CASE WHEN @Net >= 500000 THEN 0 ELSE 30000 END;
        DECLARE @Total INT = @Net + @VAT + @ShippingFee;

        -- Sinh mã đơn 11 ký tự (EH- + 8 ký tự hex) tránh trùng lặp
        SET @OrderCode = 'EH-' + UPPER(SUBSTRING(REPLACE(CONVERT(VARCHAR(36), NEWID()), '-', ''), 1, 8));
        DECLARE @AddressJSON NVARCHAR(MAX) = (
            SELECT @Name AS [name], @Phone AS [phone], @AddressText AS [address]
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
        );

        INSERT INTO dbo.orders (code, user_id, status, subtotal, discount, vat, shipping_fee, total, voucher_code, address)
        VALUES (@OrderCode, @UserId, 'pending', @Subtotal, @Discount, @VAT, @ShippingFee, @Total, @VoucherCode, @AddressJSON);

        SET @OrderId = SCOPE_IDENTITY();

        -- Thêm chi tiết đơn (Trigger trg_KiemTraVaTruTonKho sẽ tự động kiểm tra và trừ kho)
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

-- 4.2. STORE 2: Báo cáo tồn kho và cảnh báo (CURSOR + INPUT + OUTPUT)
CREATE OR ALTER PROCEDURE dbo.sp_Cursor_BaoCaoTonKhoVaCanhBao
    @NguongSapHet INT = 20,
    @TongCanhBao  INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF @NguongSapHet <= 0
    BEGIN
        RAISERROR(N'Ngưỡng sắp hết phải lớn hơn 0.', 16, 1);
        RETURN;
    END

    DECLARE @ProductId  INT;
    DECLARE @Sku        VARCHAR(32);
    DECLARE @Name       NVARCHAR(200);
    DECLARE @Stock      INT;
    DECLARE @TrangThai  NVARCHAR(50);
    DECLARE @DemHetHang INT = 0;
    DECLARE @DemSapHet  INT = 0;
    DECLARE @DemAnToan  INT = 0;

    -- 1. Khai báo cursor
    DECLARE cur_TonKho CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, sku, name, stock
        FROM dbo.products
        ORDER BY stock ASC, id ASC;

    -- 2. Mở cursor
    OPEN cur_TonKho;

    -- 3. Đọc dòng đầu tiên
    FETCH NEXT FROM cur_TonKho INTO @ProductId, @Sku, @Name, @Stock;

    -- 4. Duyệt từng dòng
    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @Stock <= 0
        BEGIN
            SET @TrangThai = N'HẾT HÀNG';
            SET @DemHetHang += 1;
        END
        ELSE IF @Stock < @NguongSapHet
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

    SET @TongCanhBao = @DemHetHang + @DemSapHet;

    PRINT FORMATMESSAGE(N'Tổng kết (ngưỡng <%d): Hết hàng=%d, Sắp hết=%d, An toàn=%d | Tổng cần nhập thêm=%d',
        @NguongSapHet, @DemHetHang, @DemSapHet, @DemAnToan, @TongCanhBao);
END;
GO
PRINT N'CÂU 4 - Đã tạo stored procedure sp_Cursor_BaoCaoTonKhoVaCanhBao.';
GO

/* --- KIỂM THỬ CÂU 4 (Quét khối từng kịch bản bên dưới và nhấn F5) ---

-- =============================================================================
-- TEST STORE 1: sp_TaoDonHangTuGioHang
-- =============================================================================
-- Kịch bản 1 (HỢP LỆ): Chuẩn bị giỏ hàng cho user_id = 6 và tạo đơn hàng áp mã WELCOME10
DELETE FROM dbo.cart_items WHERE user_id = 6;
INSERT INTO dbo.cart_items (user_id, product_id, qty) VALUES (6, 1, 2), (6, 2, 1);

DECLARE @NewOrderId INT, @NewOrderCode VARCHAR(12);
EXEC dbo.sp_TaoDonHangTuGioHang
    @UserId        = 6,
    @Name          = N'Vũ Hữu Thành',
    @Phone         = '0901234567',
    @AddressText   = N'123 Lê Lợi, Quận 1, TP.HCM',
    @PaymentMethod = 'VNPAY',
    @VoucherCode   = 'WELCOME10',
    @OrderId       = @NewOrderId OUTPUT,
    @OrderCode     = @NewOrderCode OUTPUT;

SELECT @NewOrderId AS OrderIdMoi, @NewOrderCode AS MaDonHangMoi;
SELECT * FROM dbo.orders WHERE id = @NewOrderId;
SELECT * FROM dbo.order_items WHERE order_id = @NewOrderId;
SELECT * FROM dbo.payments WHERE order_id = @NewOrderId;
SELECT * FROM dbo.cart_items WHERE user_id = 6; -- Giỏ hàng đã được xóa sạch

-- Kịch bản 2 (VI PHẠM): Gọi tạo đơn khi giỏ hàng của user_id = 6 đang trống -> Mong đợi RAISERROR + ROLLBACK
DECLARE @ErrOrderId INT, @ErrOrderCode VARCHAR(12);
EXEC dbo.sp_TaoDonHangTuGioHang
    @UserId      = 6,
    @Name        = N'Vũ Hữu Thành',
    @Phone       = '0901234567',
    @AddressText = N'123 Lê Lợi, Quận 1, TP.HCM',
    @OrderId     = @ErrOrderId OUTPUT,
    @OrderCode   = @ErrOrderCode OUTPUT;

-- =============================================================================
-- TEST STORE 2: sp_Cursor_BaoCaoTonKhoVaCanhBao
-- =============================================================================
-- Kịch bản 1 (HỢP LỆ): Chạy báo cáo với ngưỡng sắp hết = 20 (xem tab Messages và Results)
DECLARE @SoSPCanhBao INT;
EXEC dbo.sp_Cursor_BaoCaoTonKhoVaCanhBao
    @NguongSapHet = 20,
    @TongCanhBao  = @SoSPCanhBao OUTPUT;
SELECT @SoSPCanhBao AS TongSanPhamCanhBao;

-- Kịch bản 2 (VI PHẠM): Truyền ngưỡng <= 0 -> Mong đợi lỗi RAISERROR
DECLARE @SoSPErr INT;
EXEC dbo.sp_Cursor_BaoCaoTonKhoVaCanhBao
    @NguongSapHet = -5,
    @TongCanhBao  = @SoSPErr OUTPUT;

*/


/* =============================================================================
   CÂU 5 (2.0đ): 02 câu lệnh truy vấn tra cứu 3 bảng (có điều kiện ở từng bảng)
   Quy trình: Câu cơ bản -> Cây cơ bản -> Cây tối ưu (Heuristic) -> Câu tối ưu
              -> Đánh giá hiệu năng trên SQL Server (Execution Plan & Statistics)
   ============================================================================= */

-- =============================================================================
-- TRUY VẤN 1: Tra cứu đơn hàng đã hoàn tất và đã thanh toán của khách hàng
--             trong tháng 11/2026
-- 3 bảng liên hệ: orders (o) - users (u) - payments (p)
-- Điều kiện ở từng bảng:
--   + orders (o):   o.status = 'done' và o.created_at thuộc tháng 11/2026
--   + users (u):    u.role = 'customer'
--   + payments (p): p.status = 'paid'
-- =============================================================================

/* 5.1.A - CÂU LỆNH TRUY VẤN CƠ BẢN (Tích Đề-các dấu phẩy, dùng hàm YEAR/MONTH trên cột ngày) */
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
  AND YEAR(o.created_at) = 2026
  AND MONTH(o.created_at) = 11
  AND p.status = 'paid';
GO

/* 5.1.B - BIỂU THỨC ĐẠI SỐ QUAN HỆ & CÂY CƠ BẢN (cây nhị phân)
   Biểu thức:
   Π o.code, u.name, u.email, o.created_at, o.total, p.method, p.paid_at (
       σ o.user_id=u.id ∧ p.order_id=o.id ∧ u.role='customer' ∧ o.status='done'
         ∧ YEAR(o.created_at)=2026 ∧ MONTH(o.created_at)=11 ∧ p.status='paid' (
           (orders × users) × payments
       )
   )

   Cây cơ bản:
                  Π o.code, u.name, u.email, o.created_at, o.total, p.method, p.paid_at
                                           |
                  σ o.user_id=u.id ∧ p.order_id=o.id ∧ u.role='customer' ∧ o.status='done'
                    ∧ YEAR(o.created_at)=2026 ∧ MONTH(o.created_at)=11 ∧ p.status='paid'
                                           |
                                          (×)
                                         /   \
                                       (×)   payments
                                      /   \
                                  orders  users
*/

/* 5.1.C - CÂY TỐI ƯU (Áp dụng thuật toán Heuristic 7 bước + viết lại điều kiện khoảng SARGable)
   - B1-B2 (R1, R2, R4, R6, R10): Tách phép chọn σ và đẩy xuống sát các quan hệ lá.
     Đồng thời chuyển YEAR/MONTH sang điều kiện khoảng (>= '2026-11-01' AND < '2026-12-01')
     để tận dụng chỉ mục ix_orders_created_at.
   - B3 (R9): Sắp xếp nhánh lọc ít dòng nhất lên trước (orders tháng 11/2026 ~1.400 dòng).
   - B4 (R12): Gom cặp (σ_join, ×) thành phép kết nối ⋈.
   - B5-B7 (R3, R4, R7, R11): Đẩy phép chiếu Π xuống sát lá, loại bỏ thuộc tính thừa.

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

/* 5.1.D - CÂU LỆNH TRUY VẤN TỐI ƯU (Subquery lồng trong FROM + điều kiện khoảng SARGable) */
SELECT
    order_customer.code       AS MaDonHang,
    order_customer.name       AS TenKhachHang,
    order_customer.email      AS Email,
    order_customer.created_at AS NgayDat,
    order_customer.total      AS TongTien,
    p.method                  AS PhuongThucTT,
    p.paid_at                 AS NgayThanhToan
FROM (
    SELECT o.id, o.code, o.created_at, o.total, u.name, u.email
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
) AS order_customer
INNER JOIN (
    SELECT order_id, method, paid_at
    FROM dbo.payments
    WHERE status = 'paid'
) AS p ON order_customer.id = p.order_id;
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

/* 5.2.C - CÂY TỐI ƯU (Áp dụng thuật toán Heuristic 7 bước)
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
    o.code              AS MaDonHang,
    o.created_at        AS NgayDat,
    product_lines.sku   AS MaSKU,
    product_lines.name  AS TenSanPham,
    product_lines.price AS GiaBan,
    product_lines.qty   AS SoLuong
FROM (
    SELECT oi.order_id, pr.sku, pr.name, oi.price, oi.qty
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
) AS product_lines
INNER JOIN (
    SELECT id, code, created_at
    FROM dbo.orders
    WHERE status = 'done'
) AS o ON product_lines.order_id = o.id;
GO

/* --- ĐO LƯỜNG HIỆU NĂNG CÂU 5 TRÊN SSMS (Bước 5 trong hướng dẫn báo cáo) ---
   Hướng dẫn: Trên SSMS, bật Include Actual Execution Plan (Ctrl + M) và
              Include Client Statistics (Shift + Alt + S), sau đó quét khối
              từng cặp bên dưới và nhấn F5 để chụp ảnh so sánh % Query Cost & Logical Reads.

-- [SO SÁNH TRUY VẤN 1: 5.1.A vs 5.1.D]
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

-- 5.1.A (Cơ bản - Non-SARGable YEAR/MONTH)
SELECT o.code, u.name, u.email, o.created_at, o.total, p.method, p.paid_at
FROM dbo.orders o, dbo.users u, dbo.payments p
WHERE o.user_id = u.id AND p.order_id = o.id
  AND u.role = 'customer' AND o.status = 'done'
  AND YEAR(o.created_at) = 2026 AND MONTH(o.created_at) = 11
  AND p.status = 'paid';

-- 5.1.D (Tối ưu - Heuristic Subquery + SARGable Range)
SELECT order_customer.code, order_customer.name, order_customer.email,
       order_customer.created_at, order_customer.total, p.method, p.paid_at
FROM (
    SELECT o.id, o.code, o.created_at, o.total, u.name, u.email
    FROM (
        SELECT id, code, user_id, created_at, total
        FROM dbo.orders
        WHERE status = 'done' AND created_at >= '2026-11-01' AND created_at < '2026-12-01'
    ) AS o
    INNER JOIN (
        SELECT id, name, email FROM dbo.users WHERE role = 'customer'
    ) AS u ON o.user_id = u.id
) AS order_customer
INNER JOIN (
    SELECT order_id, method, paid_at FROM dbo.payments WHERE status = 'paid'
) AS p ON order_customer.id = p.order_id;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- [SO SÁNH TRUY VẤN 2: 5.2.A vs 5.2.D]
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

-- 5.2.A (Cơ bản)
SELECT o.code, o.created_at, pr.sku, pr.name, oi.price, oi.qty
FROM dbo.products pr, dbo.order_items oi, dbo.orders o
WHERE pr.id = oi.product_id AND oi.order_id = o.id
  AND pr.price >= 500000 AND oi.qty >= 2 AND o.status = 'done';

-- 5.2.D (Tối ưu - Heuristic Subquery)
SELECT o.code, o.created_at, product_lines.sku, product_lines.name, product_lines.price, product_lines.qty
FROM (
    SELECT oi.order_id, pr.sku, pr.name, oi.price, oi.qty
    FROM (SELECT id, sku, name FROM dbo.products WHERE price >= 500000) AS pr
    INNER JOIN (SELECT order_id, product_id, price, qty FROM dbo.order_items WHERE qty >= 2) AS oi
        ON pr.id = oi.product_id
) AS product_lines
INNER JOIN (SELECT id, code, created_at FROM dbo.orders WHERE status = 'done') AS o
    ON product_lines.order_id = o.id;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

*/

PRINT N'=== HOÀN TẤT HDG_traloi.sql: ĐÃ TRẢ LỜI ĐẦY ĐỦ CÂU 1-5 & KÈM TEST CASES ===';
GO