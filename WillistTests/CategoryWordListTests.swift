import Foundation
import Testing
@testable import Willist

@MainActor
struct CategoryWordListTests {
    private func emojis(_ name: String) -> String? {
        CategoryWordList.thumbnail(for: name).map { String($0.emojis) }
    }

    @Test func 목록의_모든_줄이_쓸_수_있고_낱말이_겹치지_않는다() {
        var seen: Set<String> = []
        for entry in CategoryWordList.entries + CategoryWordList.genericEntries {
            #expect(CategoryThumbnail(emojis: entry.emojis, tint: entry.tint).map { String($0.emojis) } == entry.emojis, "\(entry.emojis)")
            for word in entry.words.split(separator: " ") {
                #expect(seen.insert(String(word)).inserted, "두 번 적은 낱말: \(word)")
                #expect(emojis(String(word)) == entry.emojis, "\(word)")
            }
        }
    }

    /// 왼쪽 이름이 오른쪽 낱말과 같은 썸네일이 된다.
    @Test(arguments: [
        ("겨울 코트", "코트"), ("2026 겨울 코트", "코트"), ("롱코트", "코트"), ("등산옷", "옷"), ("여름 옷", "옷"),
        ("반려 동물", "반려동물"), ("주방 용품", "주방용품"), ("캠핑용품", "캠핑"), ("운동 기구", "운동"), ("육아템", "육아"),
        ("카메라 가방", "가방"), ("👗 옷", "옷"), ("옷/신발", "신발"), ("책들", "책"), ("생일 선물", "생일선물"),
        ("Desk setup", "책상"), ("Books", "책"), ("Winter Coats", "코트"), ("Accessories", "액세서리"), ("Gift ideas", "선물"),
        ("Home Decor", "인테리어"), ("skin care", "스킨케어"), ("옷 쇼핑", "옷"), ("패션 아이템", "패션"), ("책 위시리스트", "책"),
        ("사고 싶은 것", "위시"), ("기타", "기타"), ("일렉기타", "악기"), ("우리 집", "집"), ("유럽여행", "여행"),
        ("강남 식당", "식당"), ("가고 싶은 맛집", "맛집"), ("가고 싶은 곳", "장소"), ("동네 술집", "술집"), ("전시회", "전시"),
    ])
    func 일부만_맞아도_찾는다(_ name: String, _ word: String) {
        #expect(emojis(name) != nil)
        #expect(emojis(name) == emojis(word))
    }

    @Test func 자모가_나뉜_한글도_찾는다() {
        #expect(emojis("전자기기".decomposedStringWithCanonicalMapping) == emojis("전자기기"))
    }

    @Test(arguments: [
        ("책상", "책"), ("책장", "책"), ("산책", "책"), ("옷장", "옷"), ("노트북", "노트"), ("신발장", "신발"),
        ("carpet", "car"), ("아이템", "아이"), ("비타민", "비"),
    ])
    func 엉뚱한_낱말로_보지_않는다(_ name: String, _ word: String) {
        #expect(emojis(name) != emojis(word))
    }

    @Test(arguments: ["ㅋㅋ", "asdf", "산책", "대책", "", "2026", "!!", "아이템", "scare", "용품"])
    func 모르는_이름은_비워_둔다(_ name: String) {
        #expect(emojis(name) == nil)
    }
}
