// Câu trả lời kiểu sinh viên cho năm câu cốt lõi của Mediator. good phải từ 7 điểm, bad phải dưới 7.
export default {
  'med-v1': {
    good: [
      'Dạ Mediator là khi nhiều class cứ gọi chéo nhau lung tung, thì mình đặt một người đứng giữa. Ai có gì thì báo người đó, người đó nhớ quy tắc rồi bảo từng bên làm gì ạ.',
      'Dạ nó giống cái bàn đăng ký có chị trưởng bàn. Mấy bạn kia khỏi phải tự nhắc nhau, có gì đổi thì báo chị ấy thôi, chị ấy biết quy tắc nên chị ấy quyết định ai làm tiếp.',
      'Em lấy ví dụ sân bay ạ. Máy bay không nói chuyện với nhau mà chỉ nói với đài. Đài quyết định ai hạ cánh trước. Nhờ vậy các máy bay không phải tự thương lượng.',
      'Da mediator giai quyet chuyen cac doi tuong goi cheo nhau, sua mot cho phai mo nhieu class. Minh gom quy tac vao mot class dung giua, may class kia chi bao tin cho no thoi, khong can biet nhau.',
      'Ờ thì có nhiều đối tượng phải làm việc với nhau, nếu để tụi nó gọi nhau thì rối. Nên em tạo một class trung gian giữ hết luật. Mỗi đứa chỉ cần báo cho class đó là em vừa đổi.',
    ],
    bad: [
      'Mediator là một class đứng trước cả một hệ thống nhiều class. Người bên ngoài chỉ cần gọi vào một cửa cho đơn giản, không phải nhớ từng class phía sau.',
      'Dạ nó giống lễ tân khách sạn, khách gọi một số là lễ tân gọi bếp với dọn phòng giúp, khách khỏi phải nhớ nhiều số ạ.',
      'Mediator là khi một đối tượng thay đổi thì nó thông báo cho tất cả những bên đã đăng ký. Bên nào nhận được thì tự xử lý phần của mình.',
      'Mediator là đóng gói mỗi cách làm vào một class riêng rồi lúc chạy muốn dùng cách nào thì đổi sang cách đó ạ.',
    ],
  },
  'med-v9': {
    good: [
      'Dạ tại vì nhấn E một cái là có nhiều thứ phải chạy, nhiệm vụ rồi lời thoại rồi nhân vật đứng yên. Nếu không có người đứng giữa thì bộ dò phím E phải tự gọi hết mấy cái đó. Giờ em gom vào GameplayRoot, muốn sửa thì sửa một chỗ.',
      'Nói chuyện với NPC thì mấy phần phải khớp với nhau, đúng thứ tự. Không dùng thì thứ tự nằm lung tung ở nhiều file, sửa chỗ này quên chỗ kia. Dùng rồi thì em chỉ cần đọc GameplayRoot là biết cái gì chạy trước.',
      'Da vi mot lan noi chuyen can nhieu phan chay dung thu tu. Neu khong dung thi cac phan goi cheo nhau, de sot lam. Dung Mediator thi quy tac nam mot cho, may phan kia khong can biet nhau.',
      'Dạ em cần một trưởng bàn cho đoạn này, vì phím E, nhiệm vụ, lời thoại đều dính vô. Không có trưởng bàn thì tụi nó phải tự nhắc nhau, dễ quên lắm. Có rồi thì tụi nó chỉ báo tin, GameplayRoot lo phần còn lại.',
    ],
    bad: [
      'Dạ vì Mediator là một pattern hay và nhóm em muốn áp dụng cho đồ án, dùng thì code đẹp hơn và chuyên nghiệp hơn ạ.',
      'Dạ vì mỗi NPC có một cách nói chuyện khác nhau nên em cần đổi cách nói lúc chạy, không dùng thì phải viết if else rất dài.',
    ],
  },
  'med-v3': {
    good: [
      'Dạ ở chỗ nói chuyện với NPC ạ. Class đứng giữa là GameplayRoot. Nó lo cho InteractionDetector dò phím E, QuestTracker giữ nhiệm vụ với DialogueRunner chạy thoại. Mấy cái đó phát signal cho nó nghe.',
      'Lúc mình đứng gần nhân vật rồi bấm E đó thầy. GameplayRoot là trưởng bàn, nó điều phối bộ dò phím E, phần nhiệm vụ và phần lời thoại. Tụi nó báo bằng cách bấm chuông, tức là signal.',
      'Da o phan hoi thoai voi NPC, GameplayRoot dung giua. Cac ben la InteractionDetector, QuestTracker va DialogueRunner, tui no phat signal de bao tin.',
      'Ờ nhóm em dùng khi nói chuyện với NPC. Có cái dò phím E, cái giữ nhiệm vụ, cái chạy lời thoại. Tất cả chỉ phát tín hiệu thôi, còn GameplayRoot nghe rồi quyết định làm gì tiếp.',
    ],
    bad: [
      'Dạ ở phần nói chuyện với NPC, QuestTracker là Mediator đứng giữa, nó gọi thẳng DialogueRunner để mở lời thoại rồi khóa nhân vật lại.',
      'Dạ nhóm em dùng Mediator ở phần chấm điểm piano, chỗ ServerScores tính điểm cho người chơi ạ.',
    ],
  },
  'med-v2': {
    good: [
      'Dạ Facade thì giống lễ tân, khách ở ngoài gọi một chỗ là xong. Còn Mediator thì giống trưởng bàn, mấy bạn trong nhóm báo tin về rồi trưởng bàn quyết định ai làm gì.',
      'Facade phục vụ người bên ngoài, cho họ một cửa vào cho dễ. Mediator thì lo cho người trong nhóm phối hợp với nhau, họ có gì thì báo về, nó mới bảo từng người làm.',
      'Mediator khác Facade ở chỗ là nó giữ quy tắc phối hợp, các bên trong nhóm báo tin cho nó. Còn Facade chỉ là cửa vào cho người ngoài gọi thôi, mấy class phía sau không báo tin về.',
      'Da Facade la cho ben ngoai goi vao cho don gian, may class ben trong khong bao tin ve. Mediator thi cac thanh vien bao tin ve cho no, roi no quyet dinh ai lam gi tiep.',
      'Em phân biệt bằng một câu hỏi ạ. Người trong nhóm có báo tin về cho người đứng giữa không? Có thì là Mediator, nó nghe rồi giao việc. Không có, chỉ có khách ngoài gọi vào thì là Facade.',
      'Ờ cả hai đều có một class đứng giữa. Nhưng mà Facade thì lời gọi đi một chiều từ ngoài vào, còn Mediator thì hai chiều, bên trong báo lên rồi nó điều phối lại.',
      'Dạ ai ở ngoài cũng gọi vào một cửa thì là Facade. Còn mấy bên trong nhóm báo tin về, có người giữ quy tắc, thì là Mediator ạ.',
      'Dạ có báo tin về người đứng giữa thì là Mediator, nó bảo từng người làm gì. Không báo gì hết, chỉ có người ngoài gọi vào cho đơn giản thì là Facade.',
      'Cái nào giữ quy tắc rồi quyết định ai làm gì thì là Mediator. Cái nào chỉ là cửa vào thì là Facade, bên trong không báo về cho nó.',
      'Lễ tân là Facade, trưởng bàn là Mediator. Lễ tân tiếp khách ngoài, còn trưởng bàn lo người trong nhóm, nghe họ báo tin rồi quyết định ai làm gì.',
    ],
    bad: [
      "Mediator thì không, chỉ có người ngoài gọi vào. Facade thì các bên phía trong báo về cho người đứng giữa để phối hợp.",
      'Mediator thì phục vụ người bên ngoài, cho họ một cửa vào đơn giản, còn Facade thì giữ quy tắc phối hợp, các thành viên báo tin về rồi nó quyết định ai làm gì.',
      'Facade đứng giữa để các thành viên bên trong báo tin về rồi nó quyết định ai làm gì. Ngược lại, Mediator phục vụ khách bên ngoài, giúp gọi dễ hơn.',
      'Khác với Facade, Mediator giống lễ tân khách sạn, khách gọi một số là xong, bếp không báo tin về. Facade thì giống trưởng bàn, ai có thay đổi cũng báo về.',
      'Dạ Mediator là lễ tân, khách gọi vào cho đơn giản. Facade là trưởng bàn Hà, Nam với Linh báo tin cho Hà rồi Hà bảo họ làm gì.',
      'Da Mediator la cua vao cho nguoi ngoai goi cho de. Con Facade thi dieu phoi cac thanh vien trong nhom, ho bao tin ve cho no.',
      'Mediator tiếp khách ngoài, còn Facade lo người trong nhóm, nghe họ báo tin rồi bảo từng người làm.',
      'Dạ Mediator với Facade khác nhau ở số lượng class ạ, Facade dùng cho ít class còn Mediator dùng cho nhiều class hơn.',
    ],
  },
  'med-v7': {
    good: [
      "Dạ phần đưa tin thì đúng là Observer ạ. Nhưng GameplayRoot giữ quy tắc và quyết định bước tiếp theo nên nó là Mediator.",
      'Dạ đúng là hơi khác trong sách, mấy bên kia không giữ sẵn Mediator mà chỉ phát signal. Nhưng signal chỉ là để đưa tin thôi, đó là Observer. Còn GameplayRoot mới là đứa giữ quy tắc và quyết định bước tiếp theo, nên vẫn là Mediator ạ.',
      'Em nghĩ là cả hai ạ. Bấm chuông báo tin là Observer. Nhưng nghe chuông xong thì GameplayRoot quyết định ai làm gì, đó là việc của Mediator. Khác sách ở chỗ dùng chuông thay vì giữ tham chiếu.',
      'Da em cong nhan la khac ban trong sach. Observer chi lo dua tin, con GameplayRoot giu quy tac roi quyet dinh lam gi tiep, nen no la Mediator. Hai cai ket hop voi nhau.',
      'Phần đưa tin là Observer thì đúng rồi thầy. Mà nếu chỉ có Observer thì mỗi bên nghe xong tự lo. Ở đây có GameplayRoot hỏi nhiệm vụ rồi mới mở lời thoại, tức là có một chỗ giữ luật chung. Nên em gọi là Mediator, chỉ là cách cài hơi khác sách.',
    ],
    bad: [
      'Dạ thầy nói đúng ạ, chỉ phát signal thôi thì đây là Observer chứ không phải Mediator, nhóm em nhầm.',
      'Dạ không phải Observer đâu ạ, tại vì trong báo cáo nhóm em ghi là Mediator nên nó là Mediator.',
    ],
  },
};
