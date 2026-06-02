import { LightningElement, wire, track } from 'lwc';
import { loadScript } from 'lightning/platformResourceLoader';
import chartjs from '@salesforce/resourceUrl/chartjs';
import getDashboardChartData from '@salesforce/apex/PartnerPortalDashboardController.getDashboardChartData';

export default class DashboardCharts extends LightningElement {
    chartjsInitialized = false;
    pieChart;
    barChart;
    
    @track chartData;
    @track isLoading = true;

    @wire(getDashboardChartData)
    wiredChartData({ error, data }) {
        if (data) {
            this.chartData = data;
            this.isLoading = false;
            if (this.chartjsInitialized) {
                // Wait briefly for DOM rendering to complete, then initialize charts
                setTimeout(() => {
                    this.initializeCharts();
                }, 100);
            }
        } else if (error) {
            console.error('Error fetching dashboard chart data:', error);
            this.isLoading = false;
        }
    }

    renderedCallback() {
        if (this.chartjsInitialized) {
            return;
        }
        
        loadScript(this, chartjs)
            .then(() => {
                this.chartjsInitialized = true;
                if (this.chartData) {
                    this.initializeCharts();
                }
            })
            .catch(error => {
                console.error('Error loading Chart.js:', error);
            });
    }

    initializeCharts() {
        const pieCanvas = this.template.querySelector('.pie-chart-canvas');
        const barCanvas = this.template.querySelector('.bar-chart-canvas');
        
        if (!pieCanvas || !barCanvas) {
            return;
        }

        // Destroy existing charts to prevent memory leaks and hover rendering glitch
        if (this.pieChart) {
            this.pieChart.destroy();
        }
        if (this.barChart) {
            this.barChart.destroy();
        }

        const caseStatusCounts = this.chartData ? this.chartData.caseStatusCounts : [0, 0, 0, 0];
        const barLabels = this.chartData ? this.chartData.barLabels : [];
        const totalServers = this.chartData ? this.chartData.totalServers : [];
        const activeServers = this.chartData ? this.chartData.activeServers : [];

        const pieCtx = pieCanvas.getContext('2d');
        this.pieChart = new window.Chart(pieCtx, {
            type: 'doughnut',
            data: {
                labels: ['Resolved', 'In Progress', 'Open', 'Closed'],
                datasets: [{
                    data: caseStatusCounts,
                    backgroundColor: ['#22c55e', '#3b82f6', '#eab308', '#64748b'],
                    borderWidth: 2,
                    borderColor: '#ffffff'
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                legend: {
                    position: 'right',
                    labels: {
                        boxWidth: 12,
                        usePointStyle: true,
                        padding: 15,
                        fontColor: '#4b5563',
                        fontFamily: "'Outfit', 'Inter', sans-serif",
                        fontSize: 12,
                        fontStyle: '600'
                    }
                },
                cutoutPercentage: 65,
                tooltips: {
                    backgroundColor: 'rgba(17, 24, 39, 0.9)',
                    titleFontFamily: "'Outfit', 'Inter', sans-serif",
                    bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                    cornerRadius: 6,
                    xPadding: 10,
                    yPadding: 10
                }
            }
        });

        const barCtx = barCanvas.getContext('2d');
        this.barChart = new window.Chart(barCtx, {
            type: 'bar',
            data: {
                labels: barLabels,
                datasets: [
                    {
                        label: 'Total Servers',
                        data: totalServers,
                        backgroundColor: '#f43f5e',
                        barThickness: 12,
                        maxBarThickness: 16,
                        categoryPercentage: 0.8,
                        barPercentage: 0.9
                    },
                    {
                        label: 'Active Servers',
                        data: activeServers,
                        backgroundColor: '#22c55e',
                        barThickness: 12,
                        maxBarThickness: 16,
                        categoryPercentage: 0.8,
                        barPercentage: 0.9
                    }
                ]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                legend: {
                    position: 'bottom',
                    labels: {
                        boxWidth: 12,
                        padding: 15,
                        fontColor: '#4b5563',
                        fontFamily: "'Outfit', 'Inter', sans-serif",
                        fontSize: 12,
                        fontStyle: '600'
                    }
                },
                scales: {
                    xAxes: [{
                        gridLines: {
                            display: false
                        },
                        ticks: {
                            fontColor: '#6b7280',
                            fontFamily: "'Outfit', 'Inter', sans-serif"
                        }
                    }],
                    yAxes: [{
                        gridLines: {
                            color: '#f3f4f6',
                            drawBorder: false
                        },
                        ticks: {
                            beginAtZero: true,
                            fontColor: '#9ca3af',
                            fontFamily: "'Outfit', 'Inter', sans-serif"
                        }
                    }]
                },
                tooltips: {
                    backgroundColor: 'rgba(17, 24, 39, 0.9)',
                    titleFontFamily: "'Outfit', 'Inter', sans-serif",
                    bodyFontFamily: "'Outfit', 'Inter', sans-serif",
                    cornerRadius: 6,
                    xPadding: 10,
                    yPadding: 10
                }
            }
        });
    }
}
