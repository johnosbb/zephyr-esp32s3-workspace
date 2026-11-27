#include <zephyr/kernel.h>
#include <zephyr/device.h>
#include <zephyr/drivers/display.h>
#include <zephyr/display/cfb.h>
#include <zephyr/logging/log.h>

LOG_MODULE_REGISTER(oled_demo, LOG_LEVEL_INF);

/*
 * Catch overlay mistakes here, with a readable message, instead of at link time.
 * A misconfigured devicetree otherwise shows up as "undefined reference to
 * __device_dts_ord_<N>", which means the node is present in the devicetree but
 * no driver ever instantiated a device for it.
 */
#if !DT_HAS_CHOSEN(zephyr_display)
#error "No zephyr,display chosen node. Check that boards/esp32s3_devkitc.overlay is being applied."
#elif !DT_NODE_HAS_STATUS(DT_CHOSEN(zephyr_display), okay)
#error "The zephyr,display node is disabled. It and its parent &i2c0 both need status = okay."
#elif !DT_NODE_HAS_COMPAT(DT_CHOSEN(zephyr_display), solomon_ssd1306fb) && \
	!DT_NODE_HAS_COMPAT(DT_CHOSEN(zephyr_display), solomon_ssd1306)
#error "zephyr,display is not an SSD1306 node. Use compatible = \"solomon,ssd1306fb\" on Zephyr v4.0, or \"solomon,ssd1306\" on Zephyr v4.4 (the binding was renamed)."
#endif

/* Fetch the display chosen in the overlay (zephyr,display = &ssd1306_oled). */
static const struct device *const display = DEVICE_DT_GET(DT_CHOSEN(zephyr_display));

static void draw_banner(void)
{
    /* Initialize the character frame buffer helper. */
    if (cfb_framebuffer_init(display) < 0)
    {
        LOG_ERR("CFB init failed");
        return;
    }

    /* Optional: pick the first available font. */
    cfb_framebuffer_set_font(display, 0);

    cfb_framebuffer_clear(display, true);

    /* Text lines (aligned to 16-row color bands). */
    cfb_print(display, "Zephyr +", 2, 0);
    cfb_print(display, "SSD1306", 2, 16);
    cfb_print(display, "128x64", 2, 32);

    /* Simple box + crosshair graphic. */
    const struct cfb_position box_start = {90, 18};
    const struct cfb_position box_end = {125, 38}; /* 36x20 box area */
    const struct cfb_position h_start = {90, 28};
    const struct cfb_position h_end = {125, 28};
    const struct cfb_position v_start = {108, 18};
    const struct cfb_position v_end = {108, 38};

    cfb_draw_rect(display, &box_start, &box_end);
    cfb_draw_line(display, &h_start, &h_end);
    cfb_draw_line(display, &v_start, &v_end);

    /* Finalize the buffer and push to the panel. */
    cfb_framebuffer_finalize(display);
}

int main(void)
{
    if (!device_is_ready(display))
    {
        LOG_ERR("Display device not ready");
        return 0;
    }

    /* Ensure the panel is unblanked before drawing. */
    if (display_blanking_off(display) < 0)
    {
        LOG_ERR("Failed to unblank display");
        return 0;
    }

    draw_banner();
    LOG_INF("OLED demo ready; text + graphics drawn.");

    while (1)
    {
        k_sleep(K_SECONDS(1));
    }

    return 0;
}
