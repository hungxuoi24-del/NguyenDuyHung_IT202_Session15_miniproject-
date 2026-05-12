CREATE DATABASE IF NOT EXISTS MiniSocialNetwork;
USE MiniSocialNetwork;

-- 1. Bảng Users
CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. Bảng Posts
CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- 3. Bảng Comments (Sử dụng Cascade Delete khi Post bị xóa)
CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- 4. Bảng Likes (Ràng buộc UNIQUE để tránh like 2 lần)
CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, post_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
);

-- 5. Bảng Friends (Ràng buộc Functional Index & Check)
CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    status VARCHAR(20) CHECK (status IN ('pending', 'accepted')) DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_not_self_friend CHECK (user_id <> friend_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (friend_id) REFERENCES users(user_id)
);

-- 1. Insert Users
INSERT INTO users (username, password, email) VALUES
('nguyenvana', '123456', 'vana@gmail.com'),
('tranthib', '123456', 'thib@gmail.com'),
('leminhc', '123456', 'minhc@gmail.com'),
('phamvand', '123456', 'vand@gmail.com'),
('hoangthie', '123456', 'thie@gmail.com');

-- 2. Insert Posts
INSERT INTO posts (user_id, content, like_count, comment_count) VALUES
(1, 'Hôm nay trời đẹp quá!', 2, 2),
(2, 'Đang học MySQL transaction', 1, 1),
(3, 'Cuối tuần đi chơi thôi', 3, 2),
(1, 'Mới mua laptop mới', 1, 0),
(4, 'Chào mọi người!', 0, 1);

-- 3. Insert Comments
INSERT INTO comments (post_id, user_id, content) VALUES
(1, 2, 'Chuẩn luôn 😄'),
(1, 3, 'Đi cafe không'),
(2, 1, 'Khó nhưng hay'),
(3, 4, 'Cho đi với'),
(3, 5, 'Đi đâu thế'),
(5, 2, 'Hello bạn');

-- 4. Insert Likes
INSERT INTO likes (user_id, post_id) VALUES
(1, 2),
(2, 1),
(3, 1),
(4, 3),
(5, 3),
(1, 3),
(2, 4);

-- 5. Insert Friends
INSERT INTO friends (user_id, friend_id, status) VALUES
(1, 2, 'accepted'),
(1, 3, 'pending'),
(2, 3, 'accepted'),
(3, 4, 'pending'),
(4, 5, 'accepted');

-- Chức năng 1: Khung nhìn Hồ sơ
CREATE VIEW view_user_info AS
SELECT user_id, username, email, created_at 
FROM users;
SELECT * FROM view_user_info;

-- Chức năng 2: Đăng ký tài khoản
DELIMITER //
CREATE PROCEDURE sp_add_user (
	IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN 
	IF EXISTS (SELECT 1 FROM users WHERE username = p_username) THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Username đã tồn tại!';
	ELSEIF EXISTS (SELECT 1 FROM users WHERE email = p_email) THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: email đã tồn tại!';
	ELSE 
		INSERT INTO users(username, password, email)
        VALUES (p_username, p_password, email);
	END IF;
END //
DELIMITER ;

-- Chức năng 3: Tự động đếm tương tác
DELIMITER $$ 
-- Sau khi LIKE -> tăng like_count
CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END $$


-- Sau khi UNLIKE -> giảm like_count
CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count =
        CASE
            WHEN like_count > 0 THEN like_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;
END $$

-- Sau khi COMMENT -> tăng comment_count
CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;
END $$


-- Sau khi XÓA COMMENT -> giảm comment_count
CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0 THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;
END $$
DELIMITER ;

-- Chức năng 4: Thống kê hoạt động
DELIMITER //
CREATE PROCEDURE sp_user_activity_report()
BEGIN
	SELECT 
		u.user_id, 
        u.username,
        COUNT(DISTINCT p.post_id) total_post,
		COUNT(DISTINCT l.like_id) total_like,
        COUNT(DISTINCT c.comment_id) total_comment
    FROM users u
    LEFT JOIN posts p ON u.user_id = p.user_id
    LEFT JOIN likes l ON u.user_id = l.user_id
    LEFT JOIN comments c ON u.user_id = c.user_id
    GROUP BY u.user_id, username;
END //
DELIMITER ;

CALL sp_user_activity_report();

-- Chức năng 5: Xóa tài khoản toàn vẹn
DELIMITER // 
CREATE PROCEDURE sp_delete_user(IN p_user_id INT, OUT p_message VARCHAR(50))
BEGIN 
	-- Nếu có lỗi thì hoàn tác lại
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'Xóa thất bại - dữ liệu đã được rollback' AS message;
    END;
    
    START TRANSACTION;
    -- Xóa like của user
	DELETE FROM likes
    WHERE user_id = p_user_id;

    -- Xóa comments của user
    DELETE FROM comments
    WHERE user_id = p_user_id;

    -- Xóa bạn bè liên quan
    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    -- Xóa posts của user
    DELETE FROM posts
    WHERE user_id = p_user_id;
    
    -- Xóa user
    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;
    SET p_message = 'Xóa tài khoản thành công';
END //
DELIMITER ;

CALL sp_delete_user(1, @msg);

-- Chức năng 6: Kiểm soát kết bạn 
DELIMITER //
CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN
	IF NEW.user_id = NEW.friend_id THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: không thể kết bạn với chính mình!';
	END IF;
    
	IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.user_id
          AND friend_id = NEW.friend_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Hai người này đã là bạn hoặc đã gửi lời mời';
    END IF;

    -- 3. Đảo chiều lời mời
    IF EXISTS (
        SELECT 1
        FROM friends
        WHERE user_id = NEW.friend_id
          AND friend_id = NEW.user_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Đã tồn tại lời mời kết bạn ngược chiều';
    END IF;
END //
DELIMITER ;

-- MỎ RỘNG
CREATE TABLE post_logs (
	log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

DELIMITER //
CREATE TRIGGER tg_after_post_delete 
AFTER DELETE ON posts
FOR EACH ROW 
BEGIN 
	INSERT INTO post_logs(post_id, post_content, deleted_at)
    VALUES(OLD.post_id, OLD.content, NOW());
END //
DELIMITER ;

DELETE FROM posts
WHERE post_id = 1;
SELECT * FROM post_logs;

