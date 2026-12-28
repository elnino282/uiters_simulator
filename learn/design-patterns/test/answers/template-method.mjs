// Câu trả lời kiểu sinh viên cho năm câu cốt lõi: good phải từ 7 điểm, bad phải dưới 7.
export default {
  'tpl-v1': {
    good: [
      'Dạ thưa thầy, Template Method là khi có nhiều class làm các bước theo cùng thứ tự, chỉ khác vài bước thôi ạ. Mình viết thứ tự đó một lần ở class cha, rồi class con chỉ điền phần của mình.',
      'Dạ nó giống tờ lịch in chung ở phòng gym á thầy. Lớp nào cũng điểm danh, khởi động, tập chính, giãn cơ. Lịch chung là class cha giữ thứ tự, còn lớp yoga với lớp chạy bộ là class con, chỉ điền dòng tập chính.',
      'Ừm, vấn đề là mấy class có quy trình giống nhau nên bị chép đi chép lại code. Em đưa cái khung lên class cha, bước nào khác thì để class con tự viết. Đến lượt thì class cha gọi.',
      'da template method la class cha giu thu tu cac buoc, class con chi viet lai vai buoc rieng cua no. dung khi nhieu class lam cung mot quy trinh ma code bi lap ạ',
      'Dạ theo em hiểu là phần giống nhau thì gom lên lớp cha, có một hàm chạy các bước từ đầu tới cuối. Lớp con chỉ lo cái bước khác nhau thôi, không đổi được thứ tự.',
      'Dạ, thay vì mỗi lớp chép một tờ lịch riêng rồi sửa thì sót, mình có một lịch chung nằm ở class cha. Trong lịch có chỗ trống, class con điền chỗ trống đó.',
    ],
    bad: [
      'Dạ Template Method là mình có nhiều cách làm, mỗi cách để trong một class riêng, rồi giữ một object và nhờ nó làm, lúc chạy muốn đổi cách nào thì đổi.',
      'Dạ Template Method là class con giữ thứ tự các bước, còn class cha điền phần riêng của mình vào ạ.',
      'Dạ là một nơi có thay đổi thì tự báo cho nhiều nơi khác đã đăng ký nghe, giống như cái chuông ấy thầy.',
      'Dạ đây là một mẫu thiết kế rất phổ biến, giúp code gọn, dễ đọc, dễ bảo trì và nhóm em có dùng trong game.',
    ],
  },
  'tpl-v9': {
    good: [
      'Dạ vì thanh lực với ô điểm xoáy đều nhấn, kéo, thả như nhau. Không dùng thì chỗ nào cũng phải tự chép phần nhận chuột, sót một chỗ là có cuộc gọi đến nó đánh luôn. Dùng rồi thì phần đó chỉ viết một lần.',
      'Dạ các vùng trong bida có thao tác như nhau. Không dùng thì mỗi class tự xử lý cảm ứng, sửa một lỗi phải sửa ở nhiều nơi. Dùng thì viết một lần ở PoolPointer thôi.',
      'Ừm tại mấy chỗ kéo thả đó giống nhau, chỉ khác là kéo xong thì làm gì. Nếu mỗi chỗ một bản riêng thì dễ quên, ví dụ quên vụ cuộc gọi đến. Nên em để class cha lo, class con viết phần của nó.',
      'da vi cac vung cung nhan keo tha. neu khong dung thi phai chep code nhan ngon tay nhieu lan, de sot. dung thi class cha viet san roi, class con ngan lai',
      'Dạ em không muốn copy đoạn nhận ngón tay ra từng vùng. Vùng nào cũng nhấn rồi kéo rồi thả, nên em đưa lên PoolPointer. Sau này sửa thì sửa đúng một chỗ, thanh lực với ô xoáy đều có.',
    ],
    bad: [
      'Dạ vì người chơi cần đổi cách kéo ngay giữa trận, nên em tách mỗi cách kéo thành một class để thay cho dễ ạ.',
      'Dạ dùng Template Method thì code đẹp hơn, chuẩn hơn, dễ bảo trì và dễ mở rộng về sau ạ.',
    ],
  },
  'tpl-v2': {
    good: [
      "Template Method thì viết class con để điền vào chỗ class cha chừa ra, đang chạy không đổi được. Strategy thì giữ một object, muốn đổi thì thay object khác.",
      'Dạ Template Method thì dùng kế thừa, class con chỉ thay vài bước trong khung của class cha. Còn Strategy thì giữ một object, thay trọn cách làm và đổi được lúc đang chạy.',
      'Template Method có class cha giữ khung, class con điền vào vài bước, viết xong là cố định. Strategy thì cắm object vào nên thay lúc nào cũng được.',
      'Dạ cái Template giống lịch in sẵn, lớp yoga chỉ điền vài chỗ trống, đã là yoga thì không đổi sang chạy bộ được. Strategy giống chọn xe đi học, xe buýt hay xe máy, mỗi cái lo trọn chuyến đi, kẹt xe thì đổi. Một bên là kế thừa, một bên là giữ object.',
      'Khác với Strategy, Template Method không đổi được lúc chạy, vì nó dùng kế thừa và chỉ cho class con sửa vài bước. Strategy thì đổi nguyên cách làm bằng cách giữ một object khác.',
      'da template method la ke thua, chi thay mot vai buoc, thu tu nam o class cha. con strategy la composition, giu mot object roi nho no lam, doi duoc luc chay',
      'Strategy thì mình cầm một object, muốn đổi cả cách làm lúc nào cũng được. Ngược lại, Template Method là class con kế thừa class cha, chỉ viết lại mấy bước, thứ tự thì giữ nguyên. Nên nếu có chung thứ tự em chọn Template Method, cần đổi linh hoạt em chọn Strategy.',
      'Dạ thầy ơi, Strategy không dùng class cha class con để thay bước mà nó giữ một đối tượng, đổi được khi đang chạy. Template Method mới là kế thừa, class con chỉ điền vài bước thôi ạ.',
    ],
    bad: [
      'Strategy thì class con kế thừa class cha và viết lại vài bước. Template Method thì giữ một object khác nên đổi được lúc chạy.',
      'Template Method đổi được cả thuật toán lúc chạy, còn Strategy chỉ thay vài bước trong lớp cha.',
      'Template Method giữ một object và thay trọn cách làm lúc chạy, còn Strategy dùng kế thừa để thay vài bước.',
      'Dạ Strategy là lịch in sẵn, mỗi lớp chỉ điền vài chỗ trống. Ngược lại, Template Method giống chọn xe buýt hay xe máy, kẹt xe thì đổi cách khác, trong code là giữ một object.',
      'Khác với Template Method, Strategy dùng kế thừa, class con chỉ viết lại vài bước. Template Method thì cắm object nào vào cũng được, đổi được lúc đang chạy.',
      'da template method thi giu mot object, doi duoc luc chay, thay tron cach lam. con strategy thi ke thua class cha, thu tu co dinh, chi thay vai buoc',
      'Dạ hai cái này gần giống nhau, đều giúp code có nhiều cách làm mà không phải sửa phần chung, em thấy cái nào cũng dùng được ạ.',
    ],
  },
  'tpl-v3': {
    good: [
      'Dạ ở màn bida, chỗ nhấn kéo thả. Class cha là PoolPointer, class con là PoolPowerBar là thanh lực với PoolSpinPicker là ô chọn điểm xoáy. Hook thì có _pressed khi nhấn, _dragged khi kéo.',
      'da trong bida a thay, PoolPointer la cha, thanh luc PoolPowerBar la con, hook la pressed voi dragged',
      'Dạ em nhớ là bên bi-a, cha tên Pool Pointer, con là cái Power Bar với cái Spin Picker. Khi kéo thì nó gọi dragged, thả thì gọi released ạ.',
      'Dạ phần kéo thanh lực để đánh bida. PoolPointer giữ thứ tự nhấn, kéo, thả. Hai lớp con là thanh lực và ô điểm xoáy, tụi nó viết lại mấy bước như lúc nhấn, lúc kéo.',
    ],
    bad: [
      'Dạ em dùng ở phần tính điểm, class cha là ServerScores, mỗi trò có một class con riêng để tính điểm ạ.',
      'Dạ ở màn bida, PoolScreen là class cha, còn mấy cái khác là class con, hook thì em quên tên rồi ạ.',
    ],
  },
  'tpl-v7': {
    good: [
      'Dạ thưa thầy, AbstractClass chỉ là tên vai trò thôi chứ không bắt buộc phải có chữ abstract. PoolPointer vẫn giữ thứ tự nhấn, kéo, thả và gọi mấy bước của class con. Bước nào cũng có sẵn mặc định nên dùng thẳng được ạ.',
      'Dạ em nghĩ quan trọng là nó làm việc gì, không phải nó ghi chữ gì. PoolPointer vẫn là đứa giữ thứ tự rồi gọi xuống class con. Còn không abstract là vì các hook đều có sẵn, không cái nào bắt buộc viết.',
      'da abstract la vai tro chu khong phai tu khoa. class cha van giu thu tu va goi hook cua class con. hook nao cung co mac dinh nen khong can abstract',
      'Dạ vẫn là Template Method ạ, vì PoolPointer giữ khung còn thanh lực với ô xoáy viết lại phần riêng. Nó không cần từ khóa abstract vì mấy bước kia đã có sẵn, để trống cũng chạy.',
    ],
    bad: [
      'Dạ thầy nói đúng ạ, nó không abstract nên không phải Template Method, chắc nhóm em ghi nhầm trong báo cáo.',
      'Dạ em thấy trong báo cáo ghi là Template Method nên em gọi như vậy, với lại nhiều bạn cũng làm giống thế.',
    ],
  },
};
