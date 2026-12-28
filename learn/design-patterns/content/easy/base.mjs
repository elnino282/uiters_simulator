// Tám bài nền tảng, học trước khi vào pattern đầu tiên. Mỗi bài: một ý, một đoạn code chạy được, một câu để nhớ, ba câu hỏi.
const o = (t, why, ok) => (ok ? { t, why, ok } : { t, why });

export default [
  {
    t: 'Class và object',
    lead: 'Class là bản thiết kế. Object là món đồ thật làm ra từ bản thiết kế đó. Một bản thiết kế làm ra được nhiều món.',
    gist: {
      code: `class Student {
  String name;
  int score;
  void addScore(int n) { … }
}

Student an = new Student("An");
Student binh = new Student("Bình");
an.addScore(5);`,
      hot: ['new Student(', 'an.addScore'],
      points: ['`Student` là bản thiết kế. `an` và `binh` là hai bạn thật làm ra từ đó.', 'Mỗi bạn có điểm riêng. Cộng cho An 5 điểm thì Bình vẫn 0.'],
    },
    walk: {
      title: 'Một class, hai object',
      code: `class Student {
  String name;
  int score;

  Student(String name) {
    this.name = name;
  }
  void addScore(int n) {
    score = score + n;
  }
}

class Main {
  public static void main(String[] args) {
    Student an = new Student("An");
    Student binh = new Student("Bình");
    an.addScore(5);
    System.out.println(an.score);
    System.out.println(binh.score);
  }
}`,
      read: [
        { at: 'class Student', say: 'Bản thiết kế “sinh viên”. Chưa có sinh viên nào cả.' },
        { at: 'String name;', to: 'int score;', say: 'Thuộc tính: những gì mỗi sinh viên tự nhớ. Mỗi object có bản riêng của mình.' },
        { at: 'Student(String name) {', to: '}', say: 'Hàm tạo (constructor): chạy đúng một lần khi viết `new Student(…)`. `this.name` là tên của chính object đang được tạo.' },
        { at: 'void addScore', to: '}', say: 'Phương thức (method): việc mà một sinh viên làm được.' },
      ],
      run: [
        { at: 'new Student("An")', say: '`new` tạo ra object thứ nhất.', vars: { 'an.name': '"An"', 'an.score': 0 } },
        { at: 'new Student("Bình")', say: 'Cùng bản thiết kế, object thứ hai.', vars: { 'binh.name': '"Bình"', 'binh.score': 0 } },
        { at: 'score = score + n', say: 'Gọi `an.addScore(5)`: chỉ điểm của An tăng.', vars: { 'an.score': 5 } },
        { at: 'println(an.score)', say: 'In điểm của An.', out: '5' },
        { at: 'println(binh.score)', say: 'Điểm của Bình vẫn là 0, vì hai object không dính gì tới nhau.', out: '0' },
      ],
    },
    remember: 'Class là bản thiết kế, object là món đồ thật, `new` là lúc làm ra món đồ.',
    used: 'Cả chín pattern đều trả lời một câu hỏi: nên chia việc cho những class nào.',
    asks: [
      { id: 'base-1a', q: 'Trong `Student an = new Student("An")`, đâu là object?', options: [
        o('`Student`', '`Student` là class, tức là bản thiết kế.'), o('Thứ mà `new Student("An")` tạo ra, được `an` trỏ tới', 'Đúng: `new` tạo object, biến `an` giữ đường tới nó.', true), o('Chuỗi `"An"`', 'Đó chỉ là dữ liệu đưa vào hàm tạo để đặt tên.')] },
      { id: 'base-1b', q: 'Tạo ba sinh viên từ class `Student`. Có bao nhiêu biến `score`?', options: [
        o('Ba, mỗi object một biến riêng', 'Đúng: thuộc tính thuộc về từng object.', true), o('Một, cả ba dùng chung', 'Chỉ khi thuộc tính được khai báo `static` mới dùng chung.'), o('Không có biến nào cho tới khi gọi `addScore`', 'Thuộc tính có ngay từ lúc `new`, với giá trị ban đầu là 0.')] },
      { id: 'base-1c', q: 'Hàm tạo (constructor) chạy khi nào?', options: [
        o('Mỗi lần gọi một phương thức của object', 'Phương thức chạy khi được gọi tên, không kéo theo hàm tạo.'), o('Khi chương trình bắt đầu', 'Chương trình bắt đầu ở `main`. Chưa `new` thì chưa có hàm tạo nào chạy.'), o('Một lần, lúc viết `new`', 'Đúng: nó chuẩn bị giá trị ban đầu cho object.', true)] },
    ],
  },
  {
    t: 'Object giữ object',
    lead: 'Một object có thể giữ một object khác và nhờ nó làm giúp. Gần như pattern nào cũng dùng cách này.',
    gist: {
      code: `class Switch {
  Light light;
  void press() { light.toggle(); }
}

Light lamp = new Light();
Switch door = new Switch(lamp);
Switch bed = new Switch(lamp);`,
      hot: ['Light light;', 'light.toggle()'],
      points: ['Công tắc **giữ** một bóng đèn. Bấm công tắc thì nó nhờ bóng đèn tự đổi.', 'Nhờ object khác làm giúp như vậy gọi là **ủy quyền**.', 'Hai công tắc giữ chung một bóng đèn, nên bấm cái nào cũng đổi đúng bóng đó.'],
    },
    walk: {
      title: 'Hai công tắc, một bóng đèn',
      code: `class Light {
  boolean on = false;

  void toggle() { on = !on; }
}
class Switch {
  Light light;

  Switch(Light light) { this.light = light; }
  void press() { light.toggle(); }
}

class Main {
  public static void main(String[] args) {
    Light lamp = new Light();
    Switch door = new Switch(lamp);
    Switch bed = new Switch(lamp);
    door.press();
    System.out.println(lamp.on);  // lần 1
    bed.press();
    System.out.println(lamp.on);  // lần 2
  }
}`,
      read: [
        { at: 'Light light;', say: 'Công tắc **có một** bóng đèn (HAS-A). Biến `light` không chứa bóng đèn, nó giống sợi dây nối tới bóng đèn. Sợi dây đó gọi là tham chiếu.' },
        { at: 'void press()', say: 'Công tắc không tự phát sáng. Nó nhờ bóng đèn làm. Việc nhờ này gọi là ủy quyền. Xây class theo lối giữ một object khác rồi nhờ nó làm thì gọi là **composition**.' },
      ],
      run: [
        { at: 'new Light()', say: 'Có một bóng đèn, đang tắt.', vars: { 'lamp.on': false } },
        { at: 'Switch door', say: 'Công tắc ở cửa, nối dây tới `lamp`.', vars: { 'door.light': '→ lamp' } },
        { at: 'Switch bed', say: 'Công tắc ở giường, nối tới **cùng** bóng đèn đó. Không có bóng thứ hai.', vars: { 'bed.light': '→ lamp' } },
        { at: 'on = !on', say: 'Bấm ở cửa: đèn bật.', vars: { 'lamp.on': true } },
        { at: '// lần 1', say: 'Đèn đang sáng.', out: 'true' },
        { at: 'on = !on', say: 'Bấm ở giường: vẫn bóng đèn ấy, nên nó tắt.', vars: { 'lamp.on': false } },
        { at: '// lần 2', say: 'Đèn đã tắt. Hai biến cùng trỏ tới một object thì sửa qua biến này, biến kia cũng thấy.', out: 'false' },
      ],
    },
    remember: 'Biến kiểu class là sợi dây nối tới object. Hai dây có thể nối vào cùng một object.',
    used: 'Dùng ngay ở Strategy (giữ cách làm), State (giữ trạng thái), Facade (giữ các bộ phận bên trong). Memento thì phải cẩn thận với chuyện hai dây nối chung một object.',
    asks: [
      { id: 'base-2a', q: 'Công tắc “có một” bóng đèn. Quan hệ này gọi là gì?', options: [
        o('IS-A', 'IS-A là “là một”, dùng cho kế thừa. Công tắc không phải là một bóng đèn.'), o('HAS-A', 'Đúng: “có một”, tức là giữ object khác bên trong.', true), o('Ghi đè', 'Ghi đè là class con viết lại phương thức của class cha.')] },
      { id: 'base-2b', q: '`Light x = lamp;` rồi gọi `x.toggle()`. Chuyện gì xảy ra với `lamp`?', options: [
        o('Không đổi, vì `x` là bản sao', 'Phép gán chỉ nối thêm một dây, không sao chép object.'), o('Báo lỗi, vì một object chỉ có một biến', 'Bao nhiêu biến cùng trỏ tới một object cũng được.'), o('`lamp` cũng đổi, vì cả hai trỏ tới một object', 'Đúng: chỉ có một bóng đèn thôi.', true)] },
      { id: 'base-2c', q: '“Ủy quyền” (delegate) nghĩa là gì?', options: [
        o('Gọi object mình đang giữ để nó làm giúp', 'Đúng: `press()` chỉ gọi `light.toggle()`.', true), o('Chép code của object kia vào class mình', 'Như vậy là lặp code, trái với ủy quyền.'), o('Cho class khác kế thừa mình', 'Đó là kế thừa.')] },
    ],
  },
  {
    t: 'Kế thừa và ghi đè',
    lead: 'Class con nhận sẵn mọi thứ của class cha, rồi viết lại phần nào nó muốn làm khác.',
    gist: {
      code: `class Card {
  int maxBooks() { return 3; }
}
class TeacherCard extends Card {
  int maxBooks() { return 10; }
}`,
      hot: ['return 10;'],
      points: ['`TeacherCard` là một loại `Card`, nên có sẵn mọi thứ của `Card`.', 'Nó viết lại `maxBooks()`: thẻ thường mượn 3 cuốn, thẻ giảng viên mượn 10. Viết lại như vậy gọi là **ghi đè**.'],
    },
    walk: {
      title: 'Thẻ thư viện của sinh viên và giảng viên',
      code: `class Card {
  int maxBooks() { return 3; }

  void show() {
    System.out.println("Được mượn " + maxBooks() + " cuốn");
  }
}
class TeacherCard extends Card {
  @Override
  int maxBooks() { return 10; }
}

class Main {
  public static void main(String[] args) {
    Card a = new Card();
    a.show();
    Card b = new TeacherCard();
    b.show();
  }
}`,
      read: [
        { at: 'class Card', to: 'int maxBooks()', say: 'Class cha. Thẻ bình thường được mượn 3 cuốn.' },
        { at: 'void show()', to: '}', say: '`show()` gọi `maxBooks()`. Để ý dòng này, lát nữa có điều hay.' },
        { at: 'class TeacherCard extends Card', say: '`extends` nghĩa là kế thừa: thẻ giảng viên **là một** thẻ (IS-A). Nó có sẵn `show()` mà không phải viết.' },
        { at: '@Override', to: 'int maxBooks()', say: 'Viết lại `maxBooks()`. Đây là ghi đè (override).' },
      ],
      run: [
        { at: 'new Card()', say: 'Một thẻ bình thường.', vars: { a: 'Card' } },
        { at: 'return 3', say: '`a.show()` gọi `maxBooks()` của class cha.' },
        { at: 'a.show()', say: 'In ra 3.', out: 'Được mượn 3 cuốn' },
        { at: 'new TeacherCard()', say: 'Một thẻ giảng viên.', vars: { b: 'TeacherCard' } },
        { at: '"Được mượn "', say: '`b.show()`: chính là `show()` viết ở class cha. Nó gọi `maxBooks()`. Bản nào sẽ chạy?' },
        { at: 'return 10', say: 'Bản của class con, vì object thật là `TeacherCard`.' },
        { at: 'b.show()', say: 'Code nằm ở class cha nhưng lại gọi xuống code của class con.', out: 'Được mượn 10 cuốn' },
      ],
    },
    remember: 'Máy tìm phương thức ở class của object thật trước, dù lời gọi nằm ở class cha. Class đó không viết lại thì mới dùng bản của class cha.',
    used: 'Đây là toàn bộ bí mật của Template Method: class cha giữ quy trình, class con viết lại vài bước.',
    asks: [
      { id: 'base-3a', q: '`TeacherCard extends Card` đọc thành câu nào?', options: [
        o('Thẻ giảng viên có một thẻ', 'Đó là HAS-A, viết bằng một thuộc tính.'), o('Thẻ là một thẻ giảng viên', 'Ngược chiều: không phải thẻ nào cũng của giảng viên.'), o('Thẻ giảng viên là một thẻ', 'Đúng: kế thừa là quan hệ “là một” (IS-A).', true)] },
      { id: 'base-3b', q: 'Muốn thẻ khách chỉ được mượn 1 cuốn, viết gọn nhất là gì?', options: [
        o('Class con của `Card`, ghi đè `maxBooks()` trả về 1', 'Đúng: phần còn lại nhận sẵn từ class cha.', true), o('Chép cả class `Card` rồi sửa số', 'Chép code thì sau này sửa `show()` phải sửa hai nơi.'), o('Thêm câu `if` vào `show()`', 'Làm được, nhưng mỗi loại thẻ mới lại phải sửa class cha.')] },
      { id: 'base-3c', q: 'Vì sao `b.show()` in ra 10 dù `show()` nằm trong `Card`?', options: [
        o('Vì `b` được khai báo kiểu `Card`', 'Kiểu khai báo không quyết định bản nào chạy.'), o('Vì object thật là `TeacherCard` nên `maxBooks()` của nó chạy', 'Đúng: Java nhìn object thật lúc chạy.', true), o('Vì `TeacherCard` chép lại `show()`', '`TeacherCard` không có dòng `show()` nào, nó nhận từ class cha.')] },
    ],
  },
  {
    t: 'Interface',
    lead: 'Interface là bản cam kết: “ai theo tôi thì phải có những phương thức này”. Nó chỉ nói làm được gì, không nói làm thế nào.',
    gist: {
      code: `interface Speaker {
  void play(String song);
}
class PhoneSpeaker implements Speaker {
}
class Headphones implements Speaker {
}

Speaker s = new PhoneSpeaker();
s = new Headphones();`,
      hot: ['void play(String song);'],
      points: ['`Speaker` là lời cam kết: loa nào cũng phải có `play()`.', 'Loa ngoài và tai nghe đều giữ cam kết đó, mỗi thứ phát theo cách của mình.', 'Biến `s` nhận được cả hai, đổi lúc nào cũng được.'],
    },
    walk: {
      title: 'Cắm loa nào cũng nghe được',
      code: `interface Speaker {
  void play(String song);
}
class PhoneSpeaker implements Speaker {
  public void play(String song) {
    System.out.println("Loa ngoài: " + song);
  }
}
class Headphones implements Speaker {
  public void play(String song) {
    System.out.println("Tai nghe: " + song);
  }
}

class Main {
  public static void main(String[] args) {
    Speaker s = new PhoneSpeaker();
    s.play("Bài 1");
    s = new Headphones();
    s.play("Bài 1");
  }
}`,
      read: [
        { at: 'interface Speaker {', to: '}', say: 'Bản cam kết: cái gì gọi là `Speaker` thì phải phát được nhạc. Phương thức không có thân, vì mỗi loại phát một kiểu.' },
        { at: 'class PhoneSpeaker', to: '}', say: '`implements` nghĩa là ký vào bản cam kết. Đã ký thì phải viết `play`, không viết là máy báo lỗi.' },
        { at: 'class Headphones', to: '}', say: 'Tai nghe cũng ký bản đó, nhưng làm theo cách của nó.' },
      ],
      run: [
        { at: 'new PhoneSpeaker()', say: 'Biến `s` có kiểu `Speaker`, nên nhận được bất cứ thứ gì đã ký cam kết.', vars: { s: 'PhoneSpeaker' } },
        { at: 's.play("Bài 1")', say: 'Loa ngoài phát.', out: 'Loa ngoài: Bài 1' },
        { at: 's = new Headphones()', say: 'Cùng biến đó, đổi sang tai nghe.', vars: { s: 'Headphones' } },
        { at: '"Tai nghe: "', say: 'Lời gọi `s.play(…)` vẫn y như trước, nhưng tai nghe phát.', out: 'Tai nghe: Bài 1' },
      ],
    },
    table: [['', 'Class cha', 'Interface'], ['Từ khóa', '`extends`', '`implements`'], ['Có sẵn code để dùng lại?', 'Có', 'Thường là không'], ['Nói lên điều gì', '“Tôi là một…”', '“Tôi làm được…”']],
    remember: 'Interface nói “làm được gì”, class nói “làm thế nào”.',
    used: 'Strategy, State, Observer, Command đều cần một kiểu chung như vậy. GDScript của game không có từ khóa `interface`, nên game thường dùng class cha thay thế.',
    asks: [
      { id: 'base-4a', q: 'Trong interface, `void play(String song);` không có thân. Vì sao?', options: [
        o('Vì mỗi class tự viết cách làm của mình', 'Đúng: interface chỉ quy định phải có phương thức đó.', true), o('Vì người viết quên', 'Đây là cách viết đúng của interface.'), o('Vì phương thức đó không bao giờ chạy', 'Nó chạy, nhưng chạy bản của class cài đặt.')] },
      { id: 'base-4b', q: 'Class `Tv implements Speaker` nhưng không viết `play()`. Chuyện gì xảy ra?', options: [
        o('Chạy bình thường, `play()` không làm gì', 'Java không cho bỏ sót phương thức chưa có thân.'), o('Lỗi ngay khi biên dịch', 'Đúng: đã cam kết thì phải làm.', true), o('Tự lấy `play()` của `Headphones`', 'Hai class cùng cài đặt một interface không chia sẻ code cho nhau.')] },
      { id: 'base-4c', q: 'Biến kiểu `Speaker` giữ được gì?', options: [
        o('Chỉ `PhoneSpeaker`, vì gán nó đầu tiên', 'Ví dụ vừa rồi đã đổi sang `Headphones` mà không lỗi.'), o('Bất kỳ object nào', 'Object chưa `implements Speaker` thì không gán được.'), o('Object của mọi class đã `implements Speaker`', 'Đúng, kể cả những class sau này mới viết.', true)] },
    ],
  },
  {
    t: 'Đa hình',
    lead: 'Cùng một dòng gọi, object nào đang ở đó thì cách làm của object đó chạy. Đây là từ hay bị hỏi nhất khi vấn đáp.',
    gist: {
      code: `class Dog implements Pet {
  public String sound() { return "Gâu"; }
}
class Cat implements Pet {
  public String sound() { return "Meo"; }
}

for (Pet p : pets) {
  System.out.println(p.sound());
}`,
      hot: ['p.sound()'],
      points: ['Chỉ có một dòng gọi `p.sound()`.', '`p` đang là chó thì ra “Gâu”, đang là mèo thì ra “Meo”. Không cần câu `if` nào.'],
    },
    walk: {
      title: 'Một dòng gọi, ba kết quả',
      code: `interface Pet { String sound(); }

class Dog implements Pet {
  public String sound() { return "Gâu"; }
}
class Cat implements Pet {
  public String sound() { return "Meo"; }
}
class Duck implements Pet {
  public String sound() { return "Quạc"; }
}

class Main {
  public static void main(String[] args) {
    Pet[] pets = { new Dog(), new Cat(), new Duck() };
    for (Pet p : pets) {
      System.out.println(p.sound());
    }
  }
}`,
      read: [
        { at: 'interface Pet', say: 'Kiểu chung: thú nào cũng kêu được.' },
        { at: 'class Dog', to: '}', say: 'Mỗi con kêu một kiểu.' },
        { at: 'for (Pet p : pets)', to: '}', say: 'Đi qua từng con và bảo nó kêu. Ở đây **không có** câu `if` nào hỏi “mày là chó hay mèo”.' },
      ],
      run: [
        { at: 'Pet[] pets', say: 'Ba con thú trong một danh sách kiểu `Pet`.', vars: { pets: 'Dog, Cat, Duck' } },
        { at: 'println(p.sound())', say: 'Vòng 1: `p` là chó.', vars: { p: 'Dog' }, out: 'Gâu' },
        { at: 'println(p.sound())', say: 'Vòng 2: vẫn dòng đó, `p` là mèo.', vars: { p: 'Cat' }, out: 'Meo' },
        { at: 'println(p.sound())', say: 'Vòng 3: `p` là vịt. Thêm con thứ tư thì vòng lặp này không phải sửa.', vars: { p: 'Duck' }, out: 'Quạc' },
      ],
    },
    remember: 'Đa hình: một lời gọi, nhiều cách chạy, tùy object thật lúc đó.',
    used: 'Đa hình là thứ giúp Strategy và State bỏ được chuỗi `if else`.',
    asks: [
      { id: 'base-5a', q: 'Câu nào mô tả đúng đa hình?', options: [
        o('Một class có nhiều thuộc tính', 'Class nào cũng vậy, không liên quan.'), o('Một lời gọi, chạy khác nhau tùy object thật', 'Đúng. Học thuộc câu này để trả lời vấn đáp.', true), o('Một object đổi được class của nó', 'Object sinh ra thuộc class nào thì mãi là class đó. Chỉ biến mới trỏ sang object khác.')] },
      { id: 'base-5b', q: 'Đa hình giúp bỏ được thứ gì trong code?', options: [
        o('Chuỗi `if` hỏi “đây là loại nào”', 'Đúng: mỗi loại tự biết cách làm của mình.', true), o('Mọi vòng lặp', 'Vòng lặp vẫn còn, như trong ví dụ.'), o('Hàm tạo', 'Vẫn phải tạo object như thường.')] },
      { id: 'base-5c', q: 'Để đa hình hoạt động, các class cần có gì?', options: [
        o('Cùng tên', 'Các class phải khác tên nhau.'), o('Cùng số thuộc tính', 'Mỗi class có thuộc tính gì tùy ý.'), o('Chung một interface hoặc một class cha', 'Đúng: nhờ vậy mới gọi được qua một kiểu chung.', true)] },
    ],
  },
  {
    t: 'Phụ thuộc và ghép lỏng',
    lead: 'Class A phụ thuộc class B khi A nhắc tới B trong code. Nhắc tới càng nhiều class cụ thể thì càng khó sửa.',
    gist: {
      code: `class TightShop {
  Email email = new Email();
}

class LooseShop {
  Sender sender;
  LooseShop(Sender sender) { this.sender = sender; }
}`,
      hot: ['new Email()', 'Sender sender;'],
      points: ['`TightShop` tự tạo `Email`. Muốn đổi sang tin nhắn phải sửa chính nó: **ghép chặt**.', '`LooseShop` chỉ cần “một thứ gửi được tin”. Đưa `Email` hay `Sms` vào đều chạy: **ghép lỏng**.'],
    },
    walk: {
      title: 'Ghép chặt và ghép lỏng',
      code: `interface Sender { void send(String text); }

class Email implements Sender {
  public void send(String text) {
    System.out.println("Email: " + text);
  }
}
class Sms implements Sender {
  public void send(String text) {
    System.out.println("SMS: " + text);
  }
}

class TightShop {
  Email email = new Email();
  void sell() { email.send("Đã bán"); }
}
class LooseShop {
  Sender sender;
  LooseShop(Sender sender) { this.sender = sender; }
  void sell() { sender.send("Đã bán"); }
}

class Main {
  public static void main(String[] args) {
    new TightShop().sell();
    new LooseShop(new Sms()).sell();
  }
}`,
      read: [
        { at: 'class TightShop', to: 'void sell()', say: 'Ghép chặt: cửa hàng gọi đích danh `Email`. Muốn đổi sang SMS thì phải mở class này ra sửa.' },
        { at: 'class LooseShop', to: 'void sell()', say: 'Ghép lỏng: cửa hàng chỉ biết “một thứ gửi được tin”. Gửi bằng gì là do bên ngoài đưa vào.' },
      ],
      run: [
        { at: 'new TightShop().sell()', say: 'Luôn luôn gửi email.', out: 'Email: Đã bán' },
        { at: 'new LooseShop(new Sms())', say: 'Đưa SMS vào thì gửi SMS. Đưa email vào thì gửi email. `LooseShop` không đổi một chữ.', out: 'SMS: Đã bán' },
      ],
    },
    table: [['Thuật ngữ', 'Nói cho dễ hiểu'], ['Coupling (độ ghép)', 'Các class dính nhau tới mức nào'], ['Loose coupling (ghép lỏng)', 'Sửa class này, class kia ít bị ảnh hưởng'], ['Open/Closed', 'Thêm cái mới bằng class mới, không sửa code đang chạy tốt']],
    remember: 'Phụ thuộc vào kiểu chung, đừng phụ thuộc vào class cụ thể.',
    used: 'Khi bị hỏi “pattern này có lợi gì”, phần lớn câu trả lời là: giảm phụ thuộc, dễ thêm mới.',
    asks: [
      { id: 'base-6a', q: 'Dấu hiệu nào cho thấy `TightShop` ghép chặt với `Email`?', options: [
        o('Nó có phương thức `sell()`', 'Class nào bán hàng cũng cần phương thức đó.'), o('Nó tự viết `new Email()` ngay bên trong', 'Đúng: nó tự chọn class cụ thể nên đổi là phải sửa.', true), o('`Email` cài đặt interface `Sender`', 'Điều đó giúp ghép lỏng, nhưng `TightShop` không tận dụng.')] },
      { id: 'base-6b', q: 'Ghép lỏng có lợi gì?', options: [
        o('Chương trình chạy nhanh hơn', 'Tốc độ gần như không đổi. Lợi là ở chỗ dễ sửa.'), o('Ít class hơn', 'Thường còn nhiều class hơn.'), o('Đổi hoặc thêm một phần mà ít phải sửa phần khác', 'Đúng.', true)] },
      { id: 'base-6c', q: '“Open/Closed” khuyên điều gì?', options: [
        o('Thêm tính năng bằng code mới, hạn chế sửa code đang đúng', 'Đúng: mở để thêm, đóng với việc sửa.', true), o('Mở file ra thì phải nhớ đóng lại', 'Đó là chuyện đọc ghi file, không phải nguyên lý thiết kế.'), o('Mọi thuộc tính phải là `public`', 'Không liên quan, và `public` hết thì càng dễ dính chặt vào nhau.')] },
    ],
  },
  {
    t: 'Đọc sơ đồ UML',
    optional: true,
    lead: 'Sơ đồ lớp chỉ có hai thứ: ô là class, đường nối là quan hệ. Nhìn đầu mũi tên là biết quan hệ gì.',
    table: [['Hình', 'Tên', 'Đọc là', 'Trong code'],
      ['@inherit', 'Nét liền, tam giác rỗng', '“là một” (kế thừa)', '`extends`'],
      ['@realize', 'Nét đứt, tam giác rỗng', '“theo cam kết của”', '`implements`'],
      ['@assoc', 'Nét liền, mũi tên thường', '“biết” hoặc “giữ”', 'Có thuộc tính kiểu đó'],
      ['@depend', 'Nét đứt, mũi tên thường', '“có dùng tới”', 'Chỉ là tham số, biến tạm, hoặc `new` rồi trả ra'],
      ['@aggregate', 'Hình thoi rỗng ở một đầu', '“có một”, object đó đưa từ ngoài vào hoặc thay được', 'Hình thoi nằm phía bên giữ'],
      ['@compose', 'Hình thoi đặc ở một đầu', '“có một”, tự tạo và sở hữu', 'Hình thoi nằm phía bên giữ']],
    uml: {
      nodes: [
        { id: 'sh', kind: 'class', role: 'Bên giữ', name: 'LooseShop', members: ['- sender: Sender', '+ sell()'], x: 0, y: 0, tip: 'Dấu `-` là private, dấu `+` là public. `sender: Sender` đọc là: thuộc tính tên sender, kiểu Sender.' },
        { id: 'se', kind: 'interface', role: 'Kiểu chung', name: 'Sender', members: ['+ send(text)'], x: 2, y: 0, tip: 'Tên viết nghiêng nghĩa là interface hoặc class trừu tượng: không `new` trực tiếp được.' },
        { id: 'em', kind: 'class', role: 'Bản cụ thể', name: 'Email', members: ['+ send(text)'], x: 1, y: 1, tip: 'Class thường, `new` được.' },
        { id: 'sm', kind: 'class', role: 'Bản cụ thể', name: 'Sms', members: ['+ send(text)'], x: 3, y: 1, tip: 'Thêm một cách gửi mới là thêm một ô như thế này.' },
      ],
      edges: [
        { from: 'sh', to: 'se', kind: 'aggregate', label: 'has-a', tip: 'Hình thoi nằm ở LooseShop: cửa hàng có một Sender.' },
        { from: 'em', to: 'se', kind: 'realize', label: '', tip: 'Email implements Sender. Mũi tên chỉ từ class lên kiểu chung.' },
        { from: 'sm', to: 'se', kind: 'realize', label: '', tip: 'Sms implements Sender.' },
      ],
    },
    remember: 'Tam giác là “là một”, hình thoi là “có một”.',
    used: 'Sơ đồ chỉ nằm ở tab Đào sâu của mỗi pattern: một của ví dụ, một của game. Không xem cũng học được phần chính.',
    asks: [
      { id: 'base-7a', q: 'Mũi tên tam giác rỗng, nét liền, từ `TeacherCard` tới `Card` nghĩa là gì?', options: [
        o('`Card` kế thừa `TeacherCard`', 'Mũi tên chỉ về phía class cha, nên ngược lại mới đúng.'), o('`TeacherCard` kế thừa `Card`', 'Đúng: tam giác luôn chỉ về class cha.', true), o('`TeacherCard` giữ một `Card`', '“Giữ” thì vẽ mũi tên thường hoặc hình thoi.')] },
      { id: 'base-7b', q: 'Hình thoi nằm sát ô `LooseShop`, đầu kia là `Sender`. Ai giữ ai?', options: [
        o('`LooseShop` giữ `Sender`', 'Đúng: hình thoi nằm phía bên giữ.', true), o('`Sender` giữ `LooseShop`', 'Hình thoi không nằm ở `Sender`.'), o('Không ai giữ ai, chỉ là kế thừa', 'Kế thừa dùng tam giác, không dùng hình thoi.')] },
      { id: 'base-7c', q: 'Trong ô class, dấu `-` trước `sender` nghĩa là gì?', options: [
        o('Thuộc tính bị xóa', 'Dấu trừ ở đây không phải là bớt đi.'), o('Phương thức chưa có thân', 'Phương thức có ngoặc tròn. Đây là thuộc tính.'), o('private: chỉ class đó dùng được', 'Đúng. Dấu `+` là public.', true)] },
    ],
  },
  {
    t: 'Đọc code game',
    optional: true,
    lead: 'Game viết bằng GDScript, ngôn ngữ của Godot. Bạn không cần học hết, chỉ cần nhận ra vài chữ này là đọc được các đoạn trong bài.',
    table: [['GDScript', 'Tương đương trong Java'],
      ['`class_name A` rồi `extends B`', '`class A extends B`'],
      ['`var x: int = 0`', '`int x = 0;`'],
      ['`func f(a: int) -> bool:`', '`boolean f(int a) { … }`'],
      ['`A.new()`', '`new A()`'],
      ['`var x := 5`', '`int x = 5;` (máy tự đoán kiểu)'],
      ['`not a`, `a and b`, `a or b`', '`!a`, `a && b`, `a || b`'],
      ['`self`', '`this`'],
      ['`super(a)` viết trong hàm `f`', '`super.f(a)`: chạy bản `f` của class cha'],
      ['`Dictionary`, `d[k]`', '`Map`, `d.get(k)`: đưa khóa vào, lấy giá trị ra'],
      ['`elif`', '`else if`'],
      ['`match x:`', '`switch (x)`'],
      ['`# …` và `## …`', '`// …`: ghi chú, máy bỏ qua'],
      ['Thụt đầu dòng', 'Cặp ngoặc `{ }`'],
      ['`signal x` và `x.emit()`', 'Không có sẵn. Là cái chuông: ai muốn nghe thì đăng ký, `emit` là rung chuông']],
    snippet: { file: 'game/scripts/gameplay/mode_controller.gd', start: 8, end: 32, has: 'enum Mode', title: 'ModeController: mỗi lúc chỉ có một chế độ' },
    snippetSay: 'Đây là code thật. Class này nhớ người chơi đang làm gì: đi lại, nói chuyện, xem bản đồ… Đọc lần lượt từng lời dịch.',
    notes: [
      { line: 8, has: 'enum Mode', t: 'Danh sách các chế độ có thể có, giống `enum` trong Java.' },
      { line: 10, has: 'signal mode_changed', t: 'Khai báo một cái chuông tên `mode_changed`.' },
      { line: 12, has: 'var _mode', t: 'Biến nhớ chế độ hiện tại, ban đầu là EXPLORE (đi lại tự do). Dấu `_` ở đầu là quy ước: dùng nội bộ thôi.' },
      { line: 16, has: 'return _mode', t: '`current()` trả lời câu hỏi “đang ở chế độ nào”.' },
      { line: 27, has: 'return true', t: 'Xin đúng chế độ đang có: đồng ý luôn.' },
      { line: 29, has: 'return false', t: 'Đang bận việc khác thì từ chối. Muốn vào chế độ mới phải về EXPLORE trước.' },
      { line: 31, has: 'mode_changed.emit', t: 'Đổi xong thì rung chuông để nơi khác biết.' },
    ],
    remember: '`func` là phương thức, `var` là biến, `signal` là cái chuông, `emit` là rung chuông.',
    used: 'Game có hai phía. Client là máy người chơi: vẽ hình, nhận phím. Server là máy chủ: giữ kết quả thật để không ai gian lận. Đoạn code nào nằm trong thư mục `net` thì liên quan tới việc hai bên nói chuyện với nhau.',
    asks: [
      { id: 'base-8a', q: '`func score(summary: Dictionary) -> int:` trong Java gần giống dòng nào?', options: [
        o('`int score(Map summary) { … }`', 'Đúng: kiểu trả về nằm sau dấu `->`.', true), o('`score = new Map(int)`', '`func` là khai báo phương thức, không phải tạo object.'), o('`class score extends int`', 'Kế thừa viết bằng `extends`.')] },
      { id: 'base-8b', q: '`mode_changed.emit(_mode)` làm gì?', options: [
        o('Đổi chế độ sang `_mode`', 'Chế độ đã đổi ở dòng trước đó. Dòng này chỉ báo tin.'), o('Xóa signal', '`emit` là phát ra, không phải xóa.'), o('Báo cho mọi nơi đã đăng ký nghe rằng chế độ vừa đổi', 'Đúng: rung chuông kèm theo giá trị mới.', true)] },
      { id: 'base-8c', q: 'Vì sao điểm được chấm ở server chứ không phải ở máy người chơi?', options: [
        o('Vì máy người chơi không tính được', 'Tính được, nhưng không tin được.'), o('Vì máy người chơi có thể bị sửa để gian lận', 'Đúng: server giữ kết quả thật.', true), o('Vì Godot bắt buộc như vậy', 'Đây là lựa chọn thiết kế của nhóm, không phải luật của Godot.')] },
    ],
  },
];
