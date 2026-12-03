import { test, expect, type Page } from '@playwright/test';
import { logIn, logOut } from './game';

function centreLabel(page: Page) {
  return page.locator('#sname5'); // Название на центральной клетке карты из 11 клеток.
}

async function ownName(page: Page): Promise<string> {
  const label = centreLabel(page);
  await expect(label).toHaveAttribute('title', /^\[[^\r\n]+\]$/m);
  const names = (await label.getAttribute('title'))!.split(/\r?\n/);
  return names.find(name => name.startsWith('[') && name.endsWith(']'))!.slice(1, -1);
}

test('Карта — в списке на общей клетке свой корабль идёт первым', async ({ page, browser, baseURL }) => {
  const otherContext = await browser.newContext({ baseURL, locale: 'ru-RU' });
  const otherPage = await otherContext.newPage();
  try {
    await logIn(page);
    await logIn(otherPage);
    await expect(page.locator('#place')).toHaveText(await otherPage.locator('#place').innerText());
    const first = await ownName(page);
    const second = await ownName(otherPage);
    for (const [view, otherName] of [[page, second], [otherPage, first]] as const) {
      const label = centreLabel(view);
      // Дожидаемся, пока в списке появится и второй игрок без квадратных скобок.
      await expect.poll(
        async () => (await label.getAttribute('title'))?.split(/\r?\n/),
        { message: 'Оба корабля должны появиться на одной клетке', timeout: 20_000 },
      ).toContain(otherName);
    }

    for (const [view, name] of [[page, first], [otherPage, second]] as const) {
      const label = centreLabel(view);
      await label.hover();
      await expect.poll(
        async () => (await label.getAttribute('title'))?.split(/\r?\n/)[0],
        { message: 'Первая строка подсказки для корабля «' + name + '»' },
      ).toBe('[' + name + ']');
    }
  } finally {
    for (const view of [page, otherPage]) {
      if (await view.getByRole('button', { name: 'Logout', exact: true }).isVisible()) {
        await logOut(view);
      }
    }
    await otherContext.close();
  }
});
