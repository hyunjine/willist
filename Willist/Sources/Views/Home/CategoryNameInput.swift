/// 카테고리 이름을 입력하는 동안의 글자 수 제한.
enum CategoryNameInput {
    /// 최대 글자 수를 넘긴 입력을 잘라 돌려준다.
    /// 꽉 찬 상태에서 끝에 더 입력하면 이전 값을 지킨다.
    /// ("안" 뒤에 "ㅕ" 를 치면 "아녀" 가 되는데, 앞에서 자르면 마지막 글자가 "아" 로 깨진다)
    static func limit(old: String, new: String, max: Int = CategoryName.maxLength) -> String {
        guard new.count > max else { return new }
        if old.count == max, new.prefix(max - 1) == old.prefix(max - 1) { return old }
        return String(new.prefix(max))
    }
}
