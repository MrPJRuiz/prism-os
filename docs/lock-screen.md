# Customise the Prism OS lock screen

Both [Stable installation images](prism-1685.md) include the lock screen from build 1685. On build 1684, run **Settings → Updates → Check now** and install the available updates.

![Prism OS with a floating account selector, a split clock and date, and example weather](guide/prism-os/lock-screen.webp)

Open **Settings → Personalisation → Lock screen**. The preview follows your choices. Lock your screen to see the result. The sign-in screen uses your layout after you sign out.

- **Sign-in position** moves the account and password controls together. Choose Bottom left, Bottom centre or Middle left.
- **Clock**, **Day and date**, **Prism OS logo** and **Account picture** can each be hidden.
- **Notifications** and **Media controls** control what others can see while your session is locked.
- **Weather** adds current conditions in the upper right. Choose a regional temperature unit, Celsius or Fahrenheit. Disable **Show city name** to leave out the city.
- **Reset layout** restores the switches and position. Your picture and sign-in requirements stay the same. Open **Screen lock** to change the lock timing.

At sign-in, select the arrow beside the account name to choose another user. When a session is locked, **Switch user** keeps that session locked.

## Weather and privacy

Weather can appear before the first sign-in once the PC has internet access. Prism uses a recent local GPS fix from gpsd if available. Otherwise [IPinfo](https://ipinfo.io/) estimates a city from the public IP address. A VPN or cellular network can put that estimate in another town. A GPS fix omits the city label.

Prism rounds coordinates to two decimal places before requesting conditions from [Open-Meteo](https://open-meteo.com/). The system service refreshes every 15 minutes and checks for lost connections between requests. Offline, unavailable or stale readings disappear without an alert. The wallpaper continues to change with the time of day.

The sign-in service reads the weather and location preferences copied at sign-in and sign-out. Disabling the city label only hides its name. To stop weather requests, disable **Weather** and sign out.

[Open the complete WordPress guide](https://www.sysvoid.com/prism-os-guide/#lock-screen)
