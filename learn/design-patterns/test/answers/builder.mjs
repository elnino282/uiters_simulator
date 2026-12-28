// Câu trả lời kiểu sinh viên nói miệng cho bài Builder. Viết trước, rồi mới nới từ khóa trong content/builder.mjs.
export default {
  'bld-v1': {
    good: [
      'Dạ, Builder là khi món đồ có nhiều phần, gọi new một lần thì dễ viết nhầm thứ tự. Nên mình giao cho một người thợ lắp từng bước, đủ hết mới giao ạ.',
      'Ờ thì kiểu như mua máy tính á thầy, nhiều linh kiện quá, viết một dòng là lộn. Mình kêu thợ ráp từng món, xong mới nhận máy, mình khỏi cần biết ráp sao.',
      'da builder dung khi object co nhieu phan, ham tao dai qua de nham. minh tach viec tao ra mot class rieng, no lam tung buoc roi moi tra ve san pham',
      'Em nghĩ Builder là giao việc tạo object cho một thằng khác chuyên làm, nó làm lần lượt từng phần. Tại vì object đó có nhiều thứ quá, truyền hết vô constructor thì rối.',
      'Builder giải quyết chuyện tạo một object phức tạp ạ. Thay vì new một phát với cả đống tham số thì có một builder lo lắp dần dần, nơi cần dùng không cần biết bên trong.',
    ],
    bad: [
      'Builder là class cha giữ sẵn thứ tự các bước, còn class con thì viết lại vài bước bên trong cho hợp với nó.',
      'Builder là mình gọi một hàm, đưa loại cần tạo vào thì nó trả về ngay object đúng loại đó, khỏi cần new.',
      'Builder là có một class đứng trước che giấu hệ thống phức tạp phía sau, bên ngoài chỉ gọi một hàm là xong.',
      'Builder là đóng gói mỗi cách làm vào một class riêng rồi lúc chạy thì đổi qua đổi lại giữa các cách đó.',
    ],
  },
  'bld-v9': {
    good: [
      'Dạ vì bản đồ trường to quá, hơn ba vạn ô, đặt tay không nổi. Đổi bố cục là phải làm lại hết. Dùng Builder thì chạy lại một lệnh là xong ạ.',
      'Bản đồ có nhiều thứ lắm thầy, nền, hàng rào, đèn, cây. Không có builder thì tụi em phải ngồi kéo từng cái, mà sửa một chút là làm lại từ đầu. Có builder thì máy tự dựng, với lại bản đồ cổng A xài chung được phần nền.',
      'Tại cái bản đồ nó có cả đống thứ, ngồi đặt bằng tay chắc tới tết. Mà lỡ dời cái đường là phải sửa lại hết. Dùng builder thì chỉ việc chạy công cụ lại thôi.',
      'tai vi ban do rat lon, co may chuc nghin o nen, dat tay thi rat lau. co cong cu thi du lieu doi chi can chay lai la duoc',
      'Em dùng vì phải dựng qua nhiều bước ạ. Nếu không thì phải viết hai công cụ cho hai bản đồ, sửa bên này quên bên kia. Giờ hai cái dùng chung phần dựng nền.',
    ],
    bad: [
      'Dạ vì Builder là pattern hay, giúp code gọn gàng dễ đọc, nếu không dùng thì code sẽ rối và khó bảo trì ạ.',
      'Dạ dùng Builder để lúc người chơi vào game thì bản đồ hiện ra cho nhanh, không dùng thì game bị lag.',
    ],
  },
  'bld-v3': {
    good: [
      'Dạ ở công cụ dựng bản đồ trường. Class cha GateDemoBuilder dựng phần chung, class con CampusPixelBuilder dựng thêm nhà và cây. Có một file lệnh bảo nó dựng rồi lưu lại.',
      'Em dùng để dựng cái map trường ạ. Có hai builder là GateDemoBuilder với CampusPixelBuilder. Chạy campus_pixel_cli thì nó dựng rồi lưu ra file CampusPixelArt.',
      'da o cho dung ban do truong, class CampusPixelBuilder ke thua GateDemoBuilder, minh chay file cli roi no luu thanh file tscn, nguoi choi khong chay cai nay',
      'Thì cái khuôn viên trong game á thầy, nó do CampusPixelBuilder dựng, lập trình viên chạy lệnh để dựng, xong lưu thành một scene. Người chơi chỉ dùng bản đồ dựng sẵn thôi.',
    ],
    bad: [
      'Dạ Builder nằm ở chỗ tạo nhân vật, người chơi chọn tóc chọn áo từng bước rồi ra nhân vật.',
      'Mỗi lần người chơi vào game thì builder dựng lại bản đồ trường cho người chơi đi.',
    ],
  },
  'bld-v10': {
    good: [
      'Dạ Builder thì giao cho một người thợ riêng lắp từng bước, xong thì có một món đồ. Còn Template Method thì class cha giữ thứ tự, class con điền vào vài bước, giống lịch tập phòng gym.',
      'Cả hai đều có các bước nên dễ lẫn. Nhưng mà Builder là để tạo ra một object, do một object riêng làm. Template Method thì cha gọi xuống con, con viết phần của nó.',
      'builder thi co mot doi tuong khac lam tung buoc roi dua ra san pham, con template method thi dung ke thua, lop cha giu khung lop con viet may buoc',
      'Khác với Template Method, Builder không cần class cha class con gì hết, nó nhờ thợ lắp ra chiếc máy. Template Method thì class cha làm sẵn cái khung, chừa chỗ trống cho class con.',
      'Template Method là tờ lịch in sẵn, lớp yoga hay chạy bộ chỉ điền phần tập chính, tức là class cha gọi xuống class con. Ngược lại, Builder là thợ lắp máy, làm xong giao cho mình một sản phẩm.',
      'Dạ Builder ạ, người đọc công thức đọc từng món còn thợ thì lắp, cuối cùng ra máy. Template thì giống phòng gym, tờ lịch chung, lớp yoga điền phần tập chính của mình.',
      'Trong game thì Builder cũng có class cha class con nhưng chỉ để xài chung code. Builder là một object riêng dựng ra sản phẩm. Template Method thì class cha phải gọi xuống class con.',
      'Dạ khác ở chỗ ai làm các bước ạ. Builder thì object riêng làm, mục đích là tạo đồ. Template Method thì class con làm khi class cha gọi.',
    ],
    bad: [
      'Builder là class cha giữ thứ tự rồi gọi xuống bước của class con. Template Method là một object riêng lắp từng bước để tạo ra sản phẩm.',
      'Template Method giao cho đối tượng khác lắp từng bước rồi trả sản phẩm, còn Builder dùng kế thừa, lớp con viết các bước mà lớp cha gọi.',
      'Với Builder, class cha giữ khung, class con điền chỗ trống. Với Template Method, một object riêng làm hết rồi giao món đồ.',
      'Khác với Template Method, Builder là tờ lịch của phòng gym, class cha giữ thứ tự còn class con điền phần tập chính.',
      'Dạ Template Method dùng để tạo object, có thợ lắp từng món. Builder để class con điền vào chỗ trống mà class cha chừa sẵn.',
      'Template Method thì có người thợ lắp máy, xong mới giao. Ngược lại, Builder thì class cha gọi class con làm.',
      'builder thi lop cha goi xuong lop con, con template method thi co tho lap ra mon do',
      'Builder với Template Method gần giống nhau ạ, đều làm theo từng bước, chỉ khác tên thôi.',
      'Builder gọi một lần là có object ngay, còn Template Method thì phải làm nhiều bước mới có.',
    ],
  },
  'bld-v7': {
    good: [
      "Dạ không. Ở đây class con gọi class cha, còn Template Method thì class cha gọi xuống class con. Gọi là Builder vì một object riêng dựng bản đồ qua nhiều bước. Kế thừa chỉ để dùng lại phần chung, nên nhóm em chỉ nhận là biến thể.",
      'Dạ không phải Template Method ạ. Template Method là cha gọi xuống con, còn ở đây con gọi cha. Em gọi là Builder vì nó dựng bản đồ qua nhiều bước. Mà cũng chỉ là biến thể thôi vì không có Director.',
      'Chiều gọi ngược lại ạ. Con gọi super.build() rồi thêm nhà, thêm cây để ra bản đồ hoàn chỉnh. Thiếu Director nên chỉ là biến thể.',
      'Đúng là có kế thừa nhưng chỉ để xài lại phần chung thôi thầy. Class con chủ động gọi class cha chứ cha không gọi con. Làm xong thì ra một cái bản đồ nên em gọi là Builder.',
      'da khong phai template method vi class con goi class cha, cha khong goi xuong. muc dich la dung ra ban do truong tung buoc nen la builder, em nhan la bien the',
    ],
    bad: [
      'Dạ thầy nói đúng, thật ra là Template Method, vì class cha dựng phần chung còn class con làm thêm vài bước.',
      'Dạ vì tên class có chữ Builder nên em gọi là Builder, với lại nó cũng gọn.',
      'Dạ ở đây class cha gọi xuống bước của class con, nên nó là Builder, nó dựng bản đồ từng bước.',
    ],
  },
};
