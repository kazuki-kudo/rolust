import { expect, test } from "e2e";

test.describe("アプリの起動と画面遷移", () => {
  test("ルートからユーザプール画面を開く", async ({ app, screen }) => {
    await app.open("/");

    const heading = screen.getByRole("heading", "IAMユーザ");
    await heading.waitFor();

    await expect(heading).toBeVisible();
  });

  test("メインナビゲーションから各画面を開く", async ({ app, screen }) => {
    await app.open("/pool");

    const navigation = screen.getByRole("navigation", "メインナビゲーション");
    const poolHeading = screen.getByRole("heading", "IAMユーザ");
    await navigation.waitFor();
    await poolHeading.waitFor();

    const rolesLink = navigation.getByRole("link", "IAMロール管理");
    const rolesHeading = screen.getByRole("heading", "IAMロール管理");
    await rolesLink.tap();
    await rolesHeading.waitFor();

    const matrixLink = navigation.getByRole("link", "IAMロール割り当て");
    const matrixHeading = screen.getByRole("heading", "IAMロール割り当て");
    await matrixLink.tap();
    await matrixHeading.waitFor();

    const historyLink = navigation.getByRole("link", "申請履歴");
    const historyHeading = screen.getByRole("heading", "申請履歴");
    await historyLink.tap();
    await historyHeading.waitFor();

    await expect(navigation).toBeVisible();
    await expect(historyHeading).toBeVisible();
  });

  test("存在しないURLで案内を表示する", async ({ app, screen }) => {
    await app.open("/not-a-route");

    const notFound = screen.getByTestId("route-not-found");
    await expect(notFound).toBeVisible();
  });
});
