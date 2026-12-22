// SPDX-License-Identifier: LGPL-2.1-or-later
#include <gst/gst.h>

// decodebin can negotiate frame alignment with a hardware decoder before
// the stream dimensions are known. If that decoder then rejects the caps,
// libaom needs the frames regrouped into temporal units. Never override a
// usable hardware decoder or the normal temporal-unit software path.
typedef struct { GstBin parent; } PrismAV1;
typedef struct { GstBinClass parent; } PrismAV1Class;
G_DEFINE_TYPE(PrismAV1, prism_av1, GST_TYPE_BIN)

static GstStaticPadTemplate sink = GST_STATIC_PAD_TEMPLATE("sink",
    GST_PAD_SINK, GST_PAD_ALWAYS,
    GST_STATIC_CAPS("video/x-av1, stream-format=obu-stream, alignment=frame"));
static GstStaticPadTemplate src = GST_STATIC_PAD_TEMPLATE("src",
    GST_PAD_SRC, GST_PAD_ALWAYS, GST_STATIC_CAPS("video/x-raw"));

static void prism_av1_class_init(PrismAV1Class *klass)
{
    GstElementClass *element = GST_ELEMENT_CLASS(klass);
    gst_element_class_set_static_metadata(element, "Prism AV1 software fallback",
        "Codec/Decoder/Video", "Regroup frame-aligned AV1 for libaom", "Prism OS");
    gst_element_class_add_static_pad_template(element, &sink);
    gst_element_class_add_static_pad_template(element, &src);
}

static void expose(PrismAV1 *self, GstElement *child, const char *name)
{
    GstPad *pad = gst_element_get_static_pad(child, name);
    gst_element_add_pad(GST_ELEMENT(self), gst_ghost_pad_new(name, pad));
    gst_object_unref(pad);
}

static void prism_av1_init(PrismAV1 *self)
{
    GstElement *parser = gst_element_factory_make("av1parse", NULL);
    GstElement *decoder = gst_element_factory_make("av1dec", NULL);
    if (!parser || !decoder) {
        gst_clear_object(&parser);
        gst_clear_object(&decoder);
        GST_ERROR_OBJECT(self, "Missing av1parse or av1dec");
        return;
    }
    gst_bin_add_many(GST_BIN(self), parser, decoder, NULL);
    if (!gst_element_link(parser, decoder))
        return;
    expose(self, parser, "sink");
    expose(self, decoder, "src");
}

static gboolean plugin_init(GstPlugin *plugin)
{
    return gst_element_register(plugin, "prismav1dec", GST_RANK_MARGINAL,
                                prism_av1_get_type());
}

#define PACKAGE "prismos-av1"
GST_PLUGIN_DEFINE(GST_VERSION_MAJOR, GST_VERSION_MINOR, prismav1,
    "AV1 software fallback", plugin_init, "0.1.0", "LGPL", PACKAGE, "https://sysvoid.com")
