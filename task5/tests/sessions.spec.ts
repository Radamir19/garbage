import { test, expect } from '@playwright/test';
import { logIn, logOut, newSessionId } from './game';

test('Сессии — после Logout сохранённый ID предлагается первым', async ({ page }) => {
  const remembered = newSessionId();
  const suggested = newSessionId();
  await logIn(page, remembered);
  const isRemembered = () => page.evaluate(
    id => Object.values(localStorage).some(value => value.includes(id)), remembered
  );
  await expect.poll(isRemembered, { message: 'После входа ID записан в localStorage' }).toBe(true);
  await logOut(page);

  const field = page.getByRole('textbox');
  await page.goto('/');
  await expect(field, 'При обычном открытии сайт помнит предыдущий ID').toHaveValue(remembered);
  const retainedAfterLogout = await isRemembered();

  await page.goto('/?session=' + suggested);
  await expect.poll(
    async () => ({ retainedAfterLogout, offeredId: await field.inputValue() }),
    { message: 'После Logout ID сохраняется и предлагается первым' },
  ).toEqual({ retainedAfterLogout: true, offeredId: remembered });
});
