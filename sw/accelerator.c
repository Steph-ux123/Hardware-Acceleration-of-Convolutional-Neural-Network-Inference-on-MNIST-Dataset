/* * Device driver for the VGA video generator
 *
 * A Platform device implemented using the misc subsystem
 *
 * Stephen A. Edwards
 * Columbia University
 *
 * References:
 * Linux source: Documentation/driver-model/platform.txt
 *               drivers/misc/arm-charlcd.c
 * http://www.linuxforu.com/tag/linux-device-drivers/
 * http://free-electrons.com/docs/
 *
 * "make" to build
 * insmod vga_ball.ko
 *
 * Check code style with
 * checkpatch.pl --file --no-tree vga_ball.c
 */

#include <linux/module.h>
#include <linux/init.h>
#include <linux/errno.h>
#include <linux/version.h>
#include <linux/kernel.h>
#include <linux/platform_device.h>
#include <linux/miscdevice.h>
#include <linux/slab.h>
#include <linux/io.h>
#include <linux/of.h>
#include <linux/of_address.h>
#include <linux/fs.h>
#include <linux/uaccess.h>
#include "accelerator.h"

#define DRIVER_NAME "accelerator"

/* Device registers */

#define WRITE_INPUT_LAYER1(x) (x)
#define READ_OUTPUT_LAYER1(x) (x + 1)
#define READ_OUTPUT_VALID_LAYER1(x) (x + 2)
#define WRITE_OUTPUT_START_LAYER1(x) (x + 3)
#define WRITE_OUTPUT_LOADDONE_LAYER1(x) (x + 4)
#define WRITE_INPUT_LAYER2(x) (x + 5)
#define READ_OUTPUT_LAYER2(x) (x + 6)
#define READ_OUTPUT_VALID_LAYER2(x) (x + 7)
#define WRITE_OUTPUT_START_LAYER2(x) (x + 8)
#define WRITE_OUTPUT_LOADDONE_LAYER2(x) (x + 9)

/*
 * Information about our device
 */
struct accelerator_dev {
	struct resource res; /* Resource: our registers */
	void __iomem *virtbase; /* Where registers can be accessed in memory */
		//u8 layer1OutputBuf[LAYER1_OUTPUT_SIZE];
		//uint8_t layer1Idx;
		short layer1OutputComplete;
		short layer1ValidFlag;
		short layer1StartFlag;
		short layer1LoadDoneFlag;
		u8 readDataLayer1;

		short layer2OutputComplete;
		short layer2ValidFlag;
		short layer2StartFlag;
		short layer2LoadDoneFlag;
		u8 readDataLayer2;

		int running;
		int writeInputData;
} dev;

static void write_input_layer(int data, int layer)
{
	if (layer == 1) {
		iowrite8(data, WRITE_INPUT_LAYER1(dev.virtbase));
	} else if (layer == 2) {
		iowrite8(data, WRITE_INPUT_LAYER2(dev.virtbase));
	}
	dev.writeInputData = data;
}

static void write_start_flag(int val, int layer)
{
	if (layer == 1) {
		iowrite8(val, WRITE_OUTPUT_START_LAYER1(dev.virtbase));
		dev.layer1StartFlag = val;
	} else if (layer == 2) {
		iowrite8(val, WRITE_OUTPUT_START_LAYER2(dev.virtbase));
		dev.layer2StartFlag = val;
	}
}

static void write_load_complete_flag(int val, int layer)
{
	if (layer == 1) {
		iowrite8(val, WRITE_OUTPUT_LOADDONE_LAYER1(dev.virtbase));
		dev.layer1StartFlag = val;
	} else if (layer == 2) {
		iowrite8(val, WRITE_OUTPUT_LOADDONE_LAYER2(dev.virtbase));
		dev.layer2StartFlag = val;
	}
}


static void read_valid_layer(int layer)
{
	if (layer == 1)
		dev.layer1ValidFlag = ioread8(READ_OUTPUT_VALID_LAYER1(dev.virtbase));
	else if (layer == 2)
		dev.layer2ValidFlag = ioread8(READ_OUTPUT_VALID_LAYER2(dev.virtbase));
}

static void read_output_layer(int layer)
{
	if (layer == 1)
		dev.readDataLayer1 = ioread8(READ_OUTPUT_LAYER1(dev.virtbase));
	else if (layer == 2)
		dev.readDataLayer2 = ioread8(READ_OUTPUT_LAYER2(dev.virtbase));
}

/*
 * Handle ioctl() calls from userspace:
 * Read or write the segments on single digits.
 * Note extensive error checking of arguments
 */
static long accelerator_ioctl(struct file *f, unsigned int cmd, unsigned long arg)
{
	accelerator_arg_t vla;

	switch (cmd) {
	case ACCEL_WRITE_LAYER1_INPUT:
		if (copy_from_user(&vla, (accelerator_arg_t *) arg,
				   sizeof(accelerator_arg_t)))
			return -EACCES;
		write_input_layer(&vla.layer1.input_byte, 1);
		break;
	case ACCEL_READ_LAYER1_OUTPUT:
		read_output_layer(1);
		vla.layer1.output_byte = dev.readDataLayer1;
		if (copy_to_user((accelerator_arg_t *) arg, &vla,
				sizeof(accelerator_arg_t)))
			return -EACCES;
		break;
	case ACCEL_READ_LAYER1_VALID_F:
		read_valid_layer(1);
		vla.layer1.valid_flag = dev.layer1StartFlag;
		if (copy_to_user((accelerator_arg_t *) arg, &vla,
				sizeof(accelerator_arg_t)))
			return -EACCES;
		break;
	case ACCEL_WRITE_LAYER1_START_F:
		if (copy_from_user(&vla, (accelerator_arg_t *) arg,
				   sizeof(accelerator_arg_t)))
			return -EACCES;
		write_input_layer(&vla.layer1.start_flag, 1);
		break;
	case ACCEL_WRITE_LAYER1_LOADDONE_F:
		if (copy_from_user(&vla, (accelerator_arg_t *) arg,
				   sizeof(accelerator_arg_t)))
			return -EACCES;
		write_input_layer(&vla.layer1.load_complete_flag, 1);
		break;

	case ACCEL_WRITE_LAYER2_INPUT:
		if (copy_from_user(&vla, (accelerator_arg_t *) arg,
				   sizeof(accelerator_arg_t)))
			return -EACCES;
		write_input_layer(&vla.layer2.input_byte, 2);
		break;
	case ACCEL_READ_LAYER2_OUTPUT:
		read_output_layer(2);
		vla.layer2.output_byte = dev.readDataLayer2;
		if (copy_to_user((accelerator_arg_t *) arg, &vla,
				sizeof(accelerator_arg_t)))
			return -EACCES;
		break;
	case ACCEL_READ_LAYER2_VALID_F:
		read_valid_layer(2);
		vla.layer2.valid_flag = dev.layer2StartFlag;
		if (copy_to_user((accelerator_arg_t *) arg, &vla,
				sizeof(accelerator_arg_t)))
			return -EACCES;
		break;
	case ACCEL_WRITE_LAYER2_START_F:
		if (copy_from_user(&vla, (accelerator_arg_t *) arg,
				   sizeof(accelerator_arg_t)))
			return -EACCES;
		write_input_layer(&vla.layer2.start_flag, 2);
		break;
	case ACCEL_WRITE_LAYER2_LOADDONE_F:
		if (copy_from_user(&vla, (accelerator_arg_t *) arg,
				   sizeof(accelerator_arg_t)))
			return -EACCES;
		write_input_layer(&vla.layer2.load_complete_flag, 2);
		break;
	default:
		return -EINVAL;
	}

	return 0;
}

/* The operations our device knows how to do */
static const struct file_operations accelerator_fops = {
	.owner		= THIS_MODULE,
	.unlocked_ioctl = accelerator_ioctl,
};

/* Information about our device for the "misc" framework -- like a char dev */
static struct miscdevice accelerator_misc_device = {
	.minor		= MISC_DYNAMIC_MINOR,
	.name		= DRIVER_NAME,
	.fops		= &accelerator_fops,
};

/*
 * Initialization code: get resources (registers) and display
 * a welcome message
 */
static int __init accelerator_probe(struct platform_device *pdev)
{
        //vga_ball_color_t beige = { 0xf9, 0xe4, 0xb7 };
	int ret;

	/* Register ourselves as a misc device: creates /dev/vga_ball */
	ret = misc_register(&accelerator_misc_device);

	/* Get the address of our registers from the device tree */
	ret = of_address_to_resource(pdev->dev.of_node, 0, &dev.res);
	if (ret) {
		ret = -ENOENT;
		goto out_deregister;
	}

	/* Make sure we can use these registers */
	if (request_mem_region(dev.res.start, resource_size(&dev.res),
			       DRIVER_NAME) == NULL) {
		ret = -EBUSY;
		goto out_deregister;
	}

	/* Arrange access to our registers */
	dev.virtbase = of_iomap(pdev->dev.of_node, 0);
	if (dev.virtbase == NULL) {
		ret = -ENOMEM;
		goto out_release_mem_region;
	}

	return 0;

out_release_mem_region:
	release_mem_region(dev.res.start, resource_size(&dev.res));
out_deregister:
	misc_deregister(&accelerator_misc_device);
	return ret;
}

/* Clean-up code: release resources */
static int accelerator_remove(struct platform_device *pdev)
{
	iounmap(dev.virtbase);
	release_mem_region(dev.res.start, resource_size(&dev.res));
	misc_deregister(&accelerator_misc_device);
	return 0;
}

/* Which "compatible" string(s) to search for in the Device Tree */
#ifdef CONFIG_OF
static const struct of_device_id vga_ball_of_match[] = {
	{ .compatible = "csee4840,vga_ball-1.0" },
	{},
};
MODULE_DEVICE_TABLE(of, vga_ball_of_match);
#endif

/* Information for registering ourselves as a "platform" driver */
static struct platform_driver accelerator_driver = {
	.driver	= {
		.name	= DRIVER_NAME,
		.owner	= THIS_MODULE,
		.of_match_table = of_match_ptr(vga_ball_of_match),
	},
	.remove	= __exit_p(accelerator_remove),
};

/* Called when the module is loaded: set things up */
static int __init accelerator_init(void)
{
	pr_info(DRIVER_NAME ": init\n");
	return platform_driver_probe(&accelerator_driver, accelerator_probe);
}

/* Calball when the module is unloaded: release resources */
static void __exit accelerator_exit(void)
{
	platform_driver_unregister(&accelerator_driver);
	pr_info(DRIVER_NAME ": exit\n");
}

module_init(accelerator_init);
module_exit(accelerator_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Stephen A. Edwards, Columbia University");
MODULE_DESCRIPTION("Accelerator");
