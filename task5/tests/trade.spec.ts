import { test, expect } from '@playwright/test';
import { logIn, logOut } from './game';

function cents(text: string): number {
  return Math.round(Number(text.trim().replace(',', '.')) * 100);
}

test('Торговля — за единицу воды списывается цена из графы «Купить»', async ({ page }) => {
  await logIn(page);
  await page.getByRole('button', { name: 'Зайти в порт', exact: true }).click();
  const water = page.getByRole('row').filter({ has: page.getByRole('rowheader', { name: 'Вода', exact: true }) });
  const cells = water.getByRole('cell'); // Заголовок строки («Вода») не входит в этот набор.
  const onBoard = cells.nth(1);
  const prices = cells.nth(3);
  const balance = page.locator('#money');
  await expect(prices).toHaveText(/^\d+[.,]\d{2}\s*\/\s*\d+[.,]\d{2}$/);
  const [buyText] = (await prices.innerText()).split('/');
  const buyPrice = cents(buyText);
  const before = cents(await balance.innerText());
  const buy = water.getByRole('button', { name: 'Купить', exact: true });
  await expect(buy, 'Порт продаёт воду и разрешает покупку').toHaveClass(/btn-green/);
  await water.getByRole('spinbutton').first().fill('1');
  await buy.click();
  await expect(onBoard, 'Покупка завершена, в трюме одна единица воды').toHaveText('1');

  try {
    await expect.poll(async () => (before - cents(await balance.innerText())) / 100, {
      message: 'Списание со счёта должно совпасть с первой ценой в паре «Купить/Продать»',
    }).toBe(buyPrice / 100);
  } finally {
    // Возвращаем единицу воды в общий запас порта.
    await water.getByRole('button', { name: 'Продать', exact: true }).click();
    await expect.poll(async () => Number(await onBoard.innerText())).toBe(0);
    await logOut(page);
  }
});
