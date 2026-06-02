import { LightningElement, track, wire } from 'lwc';
import getDeviceStats from '@salesforce/apex/PartnerPortalDeviceController.getDeviceStats';

export default class DeviceManagement extends LightningElement {
    @track deviceStats = [];

    @wire(getDeviceStats)
    wiredDeviceStats({ error, data }) {
        if (data) {
            this.deviceStats = data;
        } else if (error) {
            console.error('Error fetching device stats:', error);
        }
    }

    get totalDevicesCount() {
        const stat = this.deviceStats.find(s => s.label === 'Total Devices');
        return stat ? stat.value : '0';
    }

    get activeCount() {
        const stat = this.deviceStats.find(s => s.label === 'Active');
        return stat ? stat.value : '0';
    }

    get unassignedCount() {
        const stat = this.deviceStats.find(s => s.label === 'Unassigned');
        return stat ? stat.value : '0';
    }
}
