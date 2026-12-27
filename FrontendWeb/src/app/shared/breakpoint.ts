/** The same width as $breakpoint-desktop in the styles. */
const BREAKPOINT_DESKTOP = 1024;

export const isDesktop = (): boolean => matchMedia(`(min-width: ${BREAKPOINT_DESKTOP}px)`).matches;
