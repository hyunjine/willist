# willist

사고 싶은 것들을 카테고리별 링크로 모아두고, 샀는지 체크하는 개인용 위시리스트 iOS 앱. 서버 없이 모든 데이터를 기기 안에만 저장한다.

## 주요 기능

- **카테고리** — 2열 그리드로 보여 준다. 필요할 때 추가하고, 길게 눌러 이름을 고치거나 삭제한다. 카드에는 아직 사지 않은 링크 수가 보인다.
- **카테고리 썸네일** — 카테고리 이름을 보고 기기의 AI 가 이모지 3개와 배경색을 고른다. AI 를 못 쓰면 앱에 든 단어 목록에서 고른다. 이름을 밖으로 보내지 않는다.
- **링크 저장** — URL 과 이름(선택)을 저장한다. 복사해 둔 링크가 있으면 자동으로 넣어 준다.
- **공유로 저장** — 다른 앱의 공유 목록에서 willist 를 누르면 그 앱 위에서 카테고리와 이름을 정해 바로 저장한다.
- **구입 체크** — 왼쪽 원을 탭해 구입 예정과 구입 완료를 오간다. 추가한 날짜와 구입한 날짜를 함께 보여준다.
- **썸네일** — 링크 페이지의 대표 이미지를 가져와 기기에 저장한다.
- **인앱 브라우저** — 링크를 탭하면 앱 안에서 바로 연다.

## 구조

- `Willist/` — 앱
- `WillistShare/` — 다른 앱의 공유 목록에서 링크를 저장하는 공유 확장
- `Shared/` — 앱과 확장이 함께 쓰는 코드(모델 · 저장소 · 링크 처리)와 확장의 상태 로직(`Sharing/`, 앱 테스트로 확인하려고 여기에 둔다). 앱에서만 쓸 수 있는 API 는 넣지 않는다.

데이터는 App Group(`group.com.hyunjine.willist`) 안에 저장한다. 이전 버전이 앱 안에 저장한 데이터는 새 버전을 처음 열 때 옮기고, 원본은 지우지 않는다.

## 스크린샷

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="220" alt="카테고리 그리드"><br>카테고리</td>
    <td align="center"><img src="docs/screenshots/category-detail.png" width="220" alt="링크 목록"><br>링크 목록</td>
    <td align="center"><img src="docs/screenshots/link-add.png" width="220" alt="링크 추가"><br>링크 추가</td>
  </tr>
</table>

## 기술 스택

- SwiftUI · SwiftData · iOS 26
- FoundationModels (카테고리 썸네일 · 이름 추천)
- LinkPresentation (링크 썸네일) · SafariServices (인앱 브라우저)
- [Tuist](https://tuist.dev) 4 (프로젝트 생성). 외부 라이브러리는 쓰지 않는다.

## 빌드

Xcode 26 이상과 [mise](https://mise.jdx.dev) (또는 Homebrew 로 설치한 Tuist) 가 필요하다. Tuist 버전은 `.mise.toml` 에 고정돼 있다.

```sh
mise install          # Tuist 설치 (.mise.toml)
tuist generate        # Willist.xcworkspace 생성 후 열기
```

`*.xcodeproj` · `*.xcworkspace` 는 생성물이라 커밋하지 않는다. 파일을 추가하거나 `Project.swift` 를 바꾸면 `tuist generate` 를 다시 실행한다.

디버그 빌드를 `-sampleData YES` 인자로 실행하면 샘플 데이터로 시작한다. 실제 데이터는 건드리지 않는다.

## 브랜치

작업 브랜치(`feat/#N-…` · `fix/#N-…` · `setting/#N-…`)에서 `develop/vX.Y.Z` 로 PR 을 올린다. 머지된 작업 브랜치는 자동으로 지워진다.

출시는 `develop/vX.Y.Z` 를 `release` 로 승격하는 PR 을 머지하면 된다. 태그와 GitHub Release 가 자동으로 만들어진다. 자세한 내용은 [릴리즈 가이드](docs/release.md) 를 본다.
